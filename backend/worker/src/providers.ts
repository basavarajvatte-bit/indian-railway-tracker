/**
 * Provider adapters.
 *
 * Each adapter turns one commercial API into the app's internal shape. Adding a
 * provider means adding one function here and one line in `pickAdapter` — no
 * app release is needed.
 *
 * Nothing in this file may invent a value. If an upstream field is missing, it
 * is omitted and the app shows "not available".
 */

export interface LiveStatus {
  trainNumber: string;
  trainName?: string;
  currentStationCode?: string;
  currentStationName?: string;
  nextStationCode?: string;
  nextStationName?: string;
  delayMinutes: number;
  /** 0..1 along the route, computed from the provider's own distance figures. */
  progress: number;
  /** False when the provider could only answer from a timetable. */
  isLive: boolean;
  /** Provider's own freshness stamp for the position, not our fetch time. */
  lastUpdatedAt?: string;
  trackingMode?: string;
  expectedArrival?: string;
}

export interface BoardEntry {
  trainNumber: string;
  scheduled: string;
  expected?: string;
  platform?: string;
  delayMinutes?: number;
}

export interface PnrResult {
  pnr: string;
  trainNumber: string;
  trainName?: string;
  chartPrepared: boolean;
  chartStatus?: string;
  passengers: Array<{
    index: number;
    bookingStatus: string;
    currentStatus: string;
    coach?: string;
    berth?: string;
  }>;
}

export interface Adapter {
  name: string;
  live(trainNumber: string, key: string): Promise<LiveStatus>;
  board(stationCode: string, key: string): Promise<BoardEntry[]>;
  pnr(pnr: string, key: string): Promise<PnrResult>;
  /**
   * The train's schedule, passed through untouched.
   *
   * We do not remap this: the provider's schedule shape is not something this
   * project has verified field by field, and inventing a mapping would put
   * wrong stops in front of a passenger. The app parses defensively and shows
   * "could not read schedule" rather than a guess.
   */
  schedule(trainNumber: string, key: string): Promise<unknown>;
}

const TIMEOUT_MS = 8000;

async function getJson(url: string, key: string): Promise<Record<string, unknown>> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), TIMEOUT_MS);
  try {
    const response = await fetch(url, {
      headers: { authorization: `Bearer ${key}`, accept: 'application/json' },
      signal: controller.signal,
    });
    if (response.status === 429) {
      throw new Error('provider_rate_limited');
    }
    if (!response.ok) {
      throw new Error(`provider_http_${response.status}`);
    }
    return (await response.json()) as Record<string, unknown>;
  } finally {
    clearTimeout(timer);
  }
}

function num(value: unknown, fallback = 0): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : fallback;
}

function str(value: unknown): string | undefined {
  return typeof value === 'string' && value.length > 0 ? value : undefined;
}

/** Safe access to a nested object, so a missing branch cannot throw. */
function asRecord(value: unknown): Record<string, unknown> {
  return typeof value === 'object' && value !== null ? (value as Record<string, unknown>) : {};
}

/** RailCore-style adapter. Field names must be re-checked against its docs. */
const railcore: Adapter = {
  name: 'railcore',

  async live(trainNumber: string, key: string): Promise<LiveStatus> {
    const json = await getJson(`https://api.railcore.tech/v1/trains/${trainNumber}/live`, key);
    return {
      trainNumber,
      currentStationCode: str(json.current_station_code),
      nextStationCode: str(json.next_station_code),
      delayMinutes: num(json.delay_minutes),
      progress: num(json.progress),
      expectedArrival: str(json.expected_arrival),
      // RailCore's endpoint is live-only; it documents no timetable-only mode.
      isLive: true,
    };
  },

  async board(stationCode: string, key: string): Promise<BoardEntry[]> {
    const json = await getJson(`https://api.railcore.tech/v1/stations/${stationCode}/board`, key);
    const rows = Array.isArray(json.trains) ? (json.trains as Record<string, unknown>[]) : [];
    return rows.map((row) => ({
      trainNumber: String(row.number ?? ''),
      scheduled: String(row.scheduled ?? ''),
      expected: str(row.expected),
      platform: str(row.platform),
      delayMinutes: typeof row.delay_minutes === 'number' ? row.delay_minutes : undefined,
    }));
  },

  async schedule(trainNumber: string, key: string): Promise<unknown> {
    return getJson(`https://api.railcore.tech/v1/trains/${trainNumber}`, key);
  },

  async pnr(pnr: string, key: string): Promise<PnrResult> {
    const json = await getJson(`https://api.railcore.tech/v1/pnr/${pnr}`, key);
    const rows = Array.isArray(json.passengers) ? (json.passengers as Record<string, unknown>[]) : [];
    return {
      pnr,
      trainNumber: String(json.train_number ?? ''),
      chartPrepared: json.chart_prepared === true,
      passengers: rows.map((row, index) => ({
        index: index + 1,
        bookingStatus: String(row.booking_status ?? ''),
        currentStatus: String(row.current_status ?? ''),
        coach: str(row.coach),
        berth: str(row.berth),
      })),
    };
  },
};

/**
 * RailRadar adapter.
 *
 * Field names are taken from the published response schemas for
 * `GET /v1/trains/{number}/live` and `GET /v1/pnr/{pnr}`. Nothing here guesses:
 * a field the provider does not document is not read.
 *
 * Two honesty details that come straight from their docs and changelog:
 *   * `isLive: false` means the answer is timetable-only, so the route must
 *     label it SCHEDULED, not LIVE.
 *   * Live positions come from anonymised GPS shared by RailRadar's own users,
 *     so the source string must say RailRadar, never "Indian Railways".
 */
const railradar: Adapter = {
  name: 'railradar',

  async live(trainNumber: string, key: string): Promise<LiveStatus> {
    const json = await getJson(`https://api.railradar.in/v1/trains/${trainNumber}/live`, key);
    const data = asRecord(json.data);
    const train = asRecord(data.train);
    const current = asRecord(data.currentLocation);
    const next = asRecord(data.nextHalt);

    const totalDistance = num(train.distance, 0);
    const covered = num(current.distanceFromOriginKm, 0);
    const progress =
      totalDistance > 0 ? Math.min(1, Math.max(0, covered / totalDistance)) : 0;

    return {
      trainNumber,
      trainName: str(data.trainName),
      currentStationCode: str(current.stationCode),
      currentStationName: str(current.stationName),
      nextStationCode: str(next.stationCode),
      nextStationName: str(next.stationName),
      delayMinutes: num(data.delayMinutes, 0),
      progress,
      isLive: data.isLive !== false,
      lastUpdatedAt: str(data.lastUpdatedAt),
      trackingMode: str(data.trackingMode),
    };
  },

  async board(): Promise<BoardEntry[]> {
    // The station board schema is not documented on the public page, so it is
    // not implemented. Guessing field names would produce silently empty boards.
    throw new Error('adapter_not_implemented: railradar station board');
  },

  async schedule(trainNumber: string, key: string): Promise<unknown> {
    return getJson(`https://api.railradar.in/v1/trains/${trainNumber}`, key);
  },

  async pnr(pnr: string, key: string): Promise<PnrResult> {
    const json = await getJson(`https://api.railradar.in/v1/pnr/${pnr}`, key);
    const data = asRecord(json.data);
    const train = asRecord(data.train);
    const charting = asRecord(data.charting);
    const rows = Array.isArray(data.passengers)
      ? (data.passengers as Record<string, unknown>[])
      : [];

    return {
      pnr,
      trainNumber: String(train.number ?? ''),
      trainName: str(train.name),
      chartPrepared: charting.isPrepared === true,
      chartStatus: str(charting.status),
      passengers: rows.map((row, index) => {
        const berthNumber = row.berthNumber;
        const berthCode = str(row.berthCode);
        const berth =
          berthNumber !== undefined && berthNumber !== null
            ? `${String(berthNumber)}${berthCode ? ` ${berthCode}` : ''}`
            : berthCode;
        return {
          index: num(row.passengerNumber, index + 1),
          bookingStatus: String(row.bookingStatus ?? ''),
          currentStatus: String(row.currentStatus ?? ''),
          coach: str(row.coach),
          berth,
        };
      }),
    };
  },
};

export function pickAdapter(name: string | undefined): Adapter {
  switch (name) {
    case 'railcore':
      return railcore;
    case 'railradar':
    default:
      return railradar;
  }
}
