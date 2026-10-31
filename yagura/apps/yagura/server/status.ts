import { readFile } from 'node:fs/promises';
import { request } from 'node:https';
import type { StoreConfig } from './config.ts';

export interface Stream { node: string; streamId: string; ackedSeq: string; lastReceiveNs: string; lastRecordNs: string }
export interface Agent { version: string; spoolBytes: string; spoolLimitBytes: string; paused: boolean; oldestUnackedNs: string }
export interface Status { streams: Stream[]; agents: Record<string, Agent>; diskFreeBytes: string; diskReserveBytes: string }
export interface NodeStatus { node: string; lastReceiveNs: string; lastRecordNs: string; streams: Stream[]; agent: Agent | null }
export type StoreResult = { name: string; status: Status; error: null } | { name: string; status: null; error: string };
const object = (value: unknown): Record<string, unknown> => {
  if (!value || typeof value !== 'object' || Array.isArray(value)) throw new Error('Invalid store status');
  return value as Record<string, unknown>;
};
function integer(value: unknown, signed = false): string {
  if (value === undefined) return '0';
  if (typeof value !== 'string' || !(signed ? /^(0|-?[1-9][0-9]*)$/ : /^(0|[1-9][0-9]*)$/).test(value) || value.length > 20) throw new Error('Invalid status integer');
  const number = BigInt(value);
  if (number < (signed ? -(1n << 63n) : 0n) || number > (signed ? (1n << 63n) - 1n : (1n << 64n) - 1n)) throw new Error('Invalid status integer');
  return value;
}
function text(value: unknown, max: number): string {
  if (typeof value !== 'string' || value.length > max) throw new Error('Invalid status string');
  return value;
}
export function parseStatus(input: unknown): Status {
  const value = object(input);
  const streams = value.streams ?? [];
  if (!Array.isArray(streams) || streams.length > 4096) throw new Error('Invalid status streams');
  const agents: Record<string, Agent> = Object.create(null);
  for (const [node, raw] of Object.entries(object(value.agents ?? {}))) {
    if (!/^[a-z0-9][a-z0-9-]{0,62}$/.test(node)) throw new Error('Invalid node');
    const agent = object(raw);
    if (agent.paused !== undefined && typeof agent.paused !== 'boolean') throw new Error('Invalid paused status');
    agents[node] = { version: text(agent.version ?? '', 256), spoolBytes: integer(agent.spoolBytes), spoolLimitBytes: integer(agent.spoolLimitBytes), paused: agent.paused === true, oldestUnackedNs: integer(agent.oldestUnackedNs, true) };
  }
  return {
    streams: streams.map(raw => {
      const stream = object(raw);
      const node = text(stream.node, 63);
      if (!/^[a-z0-9][a-z0-9-]{0,62}$/.test(node)) throw new Error('Invalid node');
      const streamId = text(stream.streamId, 24);
      if (!/^[A-Za-z0-9+/]{22}==$/.test(streamId) || Buffer.from(streamId, 'base64').length !== 16) throw new Error('Invalid stream ID');
      return { node, streamId, ackedSeq: integer(stream.ackedSeq), lastReceiveNs: integer(stream.lastReceiveNs, true), lastRecordNs: integer(stream.lastRecordNs, true) };
    }), agents, diskFreeBytes: integer(value.diskFreeBytes), diskReserveBytes: integer(value.diskReserveBytes)
  };
}
export function receiveState(ns: string, now: number, silentSeconds: number): 'unknown' | 'silent' | 'receiving' {
  if (ns === '0') return 'unknown';
  return BigInt(now) * 1_000_000n - BigInt(ns) > BigInt(silentSeconds) * 1_000_000_000n ? 'silent' : 'receiving';
}
export function groupNodes(status: Status): NodeStatus[] {
  const nodes = new Map<string, NodeStatus>();
  for (const stream of status.streams) {
    let node = nodes.get(stream.node);
    if (!node) {
      node = { node: stream.node, lastReceiveNs: '0', lastRecordNs: '0', streams: [], agent: status.agents[stream.node] ?? null };
      nodes.set(stream.node, node);
    }
    node.streams.push(stream);
    for (const field of ['lastReceiveNs', 'lastRecordNs'] as const) {
      const value = stream[field];
      if (value !== '0' && (node[field] === '0' || BigInt(value) > BigInt(node[field]))) node[field] = value;
    }
  }
  return [...nodes.values()].sort((a, b) => a.node.localeCompare(b.node));
}
export function timestamp(ns: string): string {
  if (ns === '0') return 'Unknown';
  const nanos = BigInt(ns);
  const millis = nanos / 1_000_000n - (nanos < 0n && nanos % 1_000_000n !== 0n ? 1n : 0n);
  return new Date(Number(millis)).toISOString();
}
export async function fetchStatus(config: StoreConfig): Promise<StoreResult> {
  try {
    const [secret, ca] = await Promise.all([readFile(config.tokenFile, 'utf8'), config.caFile ? readFile(config.caFile) : undefined]);
    const token = secret.trim();
    if (!token || /[\r\n]/.test(token)) throw new Error('Invalid reader token file');
    const body = await new Promise<Buffer>((resolve, reject) => {
      const chunks: Buffer[] = []; let bytes = 0;
      const req = request(new URL('/v1/status', config.url), { ca, headers: { authorization: `Bearer ${token}`, accept: 'application/json' } }, response => {
        if (response.statusCode !== 200) {
          response.resume(); req.destroy(); reject(new Error(`Store returned HTTP ${response.statusCode}`)); return;
        }
        response.on('data', chunk => {
          bytes += chunk.length;
          if (bytes > 1024 * 1024) req.destroy(new Error('Store status exceeds 1 MiB'));
          else chunks.push(chunk);
        });
        response.on('end', () => resolve(Buffer.concat(chunks)));
        response.on('error', reject);
        response.on('aborted', () => reject(new Error('Store response interrupted')));
      });
      const timer = setTimeout(() => req.destroy(new Error('Store request timed out')), 3000);
      req.on('close', () => clearTimeout(timer));
      req.on('error', reject); req.end();
    });
    return { name: config.name, status: parseStatus(JSON.parse(body.toString('utf8'))), error: null };
  } catch (error) {
    const message = (error as Error).message;
    // Only fixed upstream HTTP codes are shown: TLS and filesystem errors can contain private paths.
    return { name: config.name, status: null, error: /^Store returned HTTP [0-9]{3}$/.test(message) ? message : 'Store unavailable or invalid response' };
  }
}
