export interface StoreConfig { name: 'masu' | 'nisshi'; url: string; tokenFile: string; caFile?: string }
export function identityConfiguration(env: NodeJS.ProcessEnv = process.env) {
  const origin = new URL(env.ORIGIN ?? '');
  if (origin.origin !== env.ORIGIN || (origin.protocol !== 'https:' && !(origin.protocol === 'http:' && ['localhost', '127.0.0.1', '[::1]'].includes(origin.hostname)))) {
    throw new Error('ORIGIN must be an HTTPS origin (HTTP allowed only on localhost)');
  }
  if (!env.YAGURA_STATE_DIRECTORY) throw new Error('YAGURA_STATE_DIRECTORY is required');
  return { origin: origin.origin, rpID: origin.hostname, stateDirectory: env.YAGURA_STATE_DIRECTORY };
}
export function configuration(env: NodeJS.ProcessEnv = process.env) {
  const identity = identityConfiguration(env);
  const stores: StoreConfig[] = (['masu', 'nisshi'] as const).map((name) => {
    const prefix = `YAGURA_${name.toUpperCase()}`;
    const url = new URL(env[`${prefix}_URL`] ?? '');
    if (url.protocol !== 'https:' || url.username || url.password || url.search || url.hash || url.pathname !== '/') {
      throw new Error(`${prefix}_URL must be an HTTPS origin`);
    }
    const tokenFile = env[`${prefix}_TOKEN_FILE`];
    if (!tokenFile) throw new Error(`${prefix}_TOKEN_FILE is required`);
    return { name, url: url.origin, tokenFile, caFile: env[`${prefix}_CA_FILE`] };
  });
  const silentSeconds = Number(env.YAGURA_SILENT_SECONDS ?? 600);
  if (!Number.isSafeInteger(silentSeconds) || silentSeconds < 1) throw new Error('YAGURA_SILENT_SECONDS must be a positive integer');
  return { ...identity, stores, silentSeconds };
}
