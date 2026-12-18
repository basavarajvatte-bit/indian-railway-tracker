export type DataKind = 'live' | 'lastReported' | 'scheduled' | 'estimated' | 'unavailable';

export type Confidence = 'high' | 'medium' | 'low' | 'none';

export interface MetaInput {
  source: string;
  kind: DataKind;
  fetchedAt?: string;
  confidence?: Confidence;
  cached?: boolean;
  estimateMethod?: string;
  error?: string;
  message?: string;
}

/** One response shape for every endpoint, so the app has one parser. */
export function buildEnvelope(data: unknown, meta: MetaInput): unknown {
  return {
    data,
    meta: {
      source: meta.source,
      kind: meta.kind,
      fetchedAt: meta.fetchedAt ?? new Date().toISOString(),
      confidence: meta.confidence ?? 'none',
      cached: meta.cached ?? false,
      ...(meta.estimateMethod ? { estimateMethod: meta.estimateMethod } : {}),
      ...(meta.error ? { error: meta.error } : {}),
      ...(meta.message ? { message: meta.message } : {}),
    },
  };
}
