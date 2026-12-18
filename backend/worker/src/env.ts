export interface Env {
  /** Provider API key. Set with `wrangler secret put PROVIDER_KEY`. Never in git. */
  PROVIDER_KEY?: string;
  /** Adapter to use: 'railcore' | 'railradar'. Defaults to 'railcore'. */
  PROVIDER_NAME?: string;
  /** KV namespace used for response caching and the monthly quota counter. */
  CACHE: KVNamespace;
  /** Hard monthly request ceiling, so a runaway client cannot burn the quota. */
  MONTHLY_QUOTA?: string;
  /** Hard daily ceiling, so the monthly budget is not spent in one sitting. */
  DAILY_QUOTA?: string;
  /** PNR lookups are off unless this is explicitly 'true'. */
  ENABLE_PNR?: string;
  DEPLOY_VERSION?: string;
}
