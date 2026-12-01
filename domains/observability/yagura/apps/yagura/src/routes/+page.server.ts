import { configuration } from '../../server/config.ts';
import { fetchStatus, groupNodes, receiveState, timestamp } from '../../server/status.ts';
import type { PageServerLoad } from './$types';
export const load: PageServerLoad = async () => {
  const config = configuration();
  const now = Date.now();
  const stores = await Promise.all(config.stores.map(fetchStatus));
  return {
    checkedAt: new Date(now).toISOString(), silentSeconds: config.silentSeconds,
    stores: stores.map(store => ({ ...store, rows: store.status ? groupNodes(store.status).map(node => ({
      ...node, state: receiveState(node.lastReceiveNs, now, config.silentSeconds), receivedAt: timestamp(node.lastReceiveNs),
      recordAt: timestamp(node.lastRecordNs), streams: node.streams.map(stream => ({
        ...stream, receivedAt: timestamp(stream.lastReceiveNs), recordAt: timestamp(stream.lastRecordNs)
      }))
    })) : [] }))
  };
};
