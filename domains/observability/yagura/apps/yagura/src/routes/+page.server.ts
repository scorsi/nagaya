import { configuration } from '../../server/config.ts';
import { fetchStatus, receiveState, timestamp } from '../../server/status.ts';
import type { PageServerLoad } from './$types';
export const load: PageServerLoad = async () => {
  const config = configuration();
  const now = Date.now();
  const stores = await Promise.all(config.stores.map(fetchStatus));
  return {
    checkedAt: new Date(now).toISOString(), silentSeconds: config.silentSeconds,
    stores: stores.map(store => ({ ...store, rows: store.status?.streams.map(stream => ({
      ...stream, state: receiveState(stream.lastReceiveNs, now, config.silentSeconds), receivedAt: timestamp(stream.lastReceiveNs),
      recordAt: timestamp(stream.lastRecordNs), agent: store.status!.agents[stream.node] ?? null
    })) ?? [] }))
  };
};
