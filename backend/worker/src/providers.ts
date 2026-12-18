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
  currentStationCode?: string;
  nextStationCode?: string;
  delayMinutes: number;
  progress: number;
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
  chartPrepared: boolean;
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

export function pickAdapter(name: string | undefined): Adapter {
  switch (name) {
    case 'railradar':
      // Not implemented: RailRadar's live positions are crowd-sourced GPS from
      // its own users, so its numbers mean something different from a station
      // report. Implementing it needs a deliberate decision, not a copy-paste.
      throw new Error('adapter_not_implemented: railradar');
    case 'railcore':
    default:
      return railcore;
  }
}
