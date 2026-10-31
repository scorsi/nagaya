import { test } from 'node:test';
import assert from 'node:assert/strict';
import { groupNodes, parseStatus, receiveState, timestamp } from '../server/status.ts';
import { configuration } from '../server/config.ts';

const stream = { node: 'node-a', streamId: 'AQEBAQEBAQEBAQEBAQEBAQ==', ackedSeq: '18446744073709551615', lastReceiveNs: '1793430000000000001', lastRecordNs: '1793400000000000000' };

test('protojson keeps uint64 precision, paused snapshot and default fields', () => {
  const status = parseStatus({ streams: [stream], agents: { 'node-a': { paused: true, spoolBytes: '9999999999999999999' } }, diskFreeBytes: '100', diskReserveBytes: '200' });
  assert.equal(status.streams[0].ackedSeq, '18446744073709551615');
  assert.equal(status.agents['node-a'].paused, true);
  assert.equal(status.agents['node-a'].spoolLimitBytes, '0');
  assert.equal(BigInt(status.diskFreeBytes) < BigInt(status.diskReserveBytes), true);
  assert.deepEqual(parseStatus({}).streams, []);
  assert.equal(parseStatus({ streams: [{ ...stream, lastRecordNs: '-9223372036854775808' }] }).streams[0].lastRecordNs, '-9223372036854775808');
  assert.equal(timestamp('-1'), '1969-12-31T23:59:59.999Z');
});

test('silence uses receive time, not historical record time; zero is unknown', () => {
  const now = Number(BigInt(stream.lastReceiveNs) / 1_000_000n);
  assert.equal(receiveState(stream.lastReceiveNs, now + 599999, 600), 'receiving');
  assert.equal(receiveState(stream.lastReceiveNs, now + 600001, 600), 'silent');
  assert.equal(receiveState('0', now, 600), 'unknown');
  assert.equal(timestamp(stream.lastReceiveNs), new Date(now).toISOString());
});

test('node delivery uses all known streams without repeating its agent snapshot', () => {
  const old = { ...stream, streamId: Buffer.alloc(16, 2).toString('base64'), ackedSeq: '7', lastReceiveNs: '1793420000000000000', lastRecordNs: '1793440000000000000' };
  const unknown = { ...stream, streamId: Buffer.alloc(16, 3).toString('base64'), lastReceiveNs: '0', lastRecordNs: '0' };
  const now = Number(BigInt(stream.lastReceiveNs) / 1_000_000n);
  for (const streams of [[old, stream, unknown], [unknown, stream, old]]) {
    const status = parseStatus({ streams, agents: { 'node-a': { paused: true } } });
    const nodes = groupNodes(status);
    assert.equal(nodes.length, 1);
    const node = nodes[0];
    assert.equal(node.node, 'node-a');
    assert.equal(node.lastReceiveNs, stream.lastReceiveNs);
    assert.equal(node.lastRecordNs, old.lastRecordNs);
    assert.equal(receiveState(node.lastReceiveNs, now, 600), 'receiving');
    assert.equal(node.agent, status.agents['node-a']);
    assert.deepEqual(node.streams.map(s => [s.streamId, s.ackedSeq]), streams.map(s => [s.streamId, s.ackedSeq]));
  }
  const [silent] = groupNodes(parseStatus({ streams: [old, unknown] }));
  assert.equal(receiveState(silent.lastReceiveNs, now, 600), 'silent');
  assert.equal(silent.agent, null);
  const [empty] = groupNodes(parseStatus({ streams: [unknown] }));
  assert.equal(receiveState(empty.lastReceiveNs, now, 600), 'unknown');
  assert.equal(empty.lastRecordNs, '0');
  assert.deepEqual(groupNodes(parseStatus({})), []);
});

test('node timestamps keep nanosecond precision and treat zero as unknown, not newer than negative times', () => {
  const streams = [
    { ...stream, lastReceiveNs: '9223372036854000001', lastRecordNs: '-2' },
    { ...stream, streamId: Buffer.alloc(16, 2).toString('base64'), lastReceiveNs: '9223372036854000002', lastRecordNs: '-1' },
    { ...stream, streamId: Buffer.alloc(16, 3).toString('base64'), lastReceiveNs: '0', lastRecordNs: '0' },
    { ...stream, node: 'node-b', lastReceiveNs: '-2', lastRecordNs: '-2' },
    { ...stream, node: 'node-b', streamId: Buffer.alloc(16, 4).toString('base64'), lastReceiveNs: '-1', lastRecordNs: '0' }
  ];
  for (const input of [streams, [...streams].reverse()]) {
    const nodes = groupNodes(parseStatus({ streams: input }));
    assert.deepEqual(nodes.map(node => [node.node, node.lastReceiveNs, node.lastRecordNs]), [
      ['node-a', '9223372036854000002', '-1'], ['node-b', '-1', '-2']
    ]);
  }
});

test('malformed upstream state is refused, including overflow and wrong wire types', () => {
  for (const bad of [
    { streams: [{ ...stream, ackedSeq: 42 }] },
    { streams: [{ ...stream, lastReceiveNs: '9223372036854775808' }] },
    { streams: [{ ...stream, streamId: '01010101' }] },
    { agents: { 'node-a': { paused: 'false' } } },
    { streams: [{ ...stream, lastRecordNs: '-9223372036854775809' }] },
    { diskFreeBytes: '-1' }, { streams: Array(4097).fill(stream) },
  ]) assert.throws(() => parseStatus(bad));
});

test('configuration refuses remote HTTP, credential-bearing URLs and invalid silence thresholds', () => {
  const env = { ORIGIN: 'https://ui.example.test', YAGURA_STATE_DIRECTORY: '/tmp/yagura', YAGURA_MASU_URL: 'https://masu.example.test', YAGURA_MASU_TOKEN_FILE: '/secret', YAGURA_NISSHI_URL: 'https://nisshi.example.test', YAGURA_NISSHI_TOKEN_FILE: '/secret' };
  assert.equal(configuration(env).stores.length, 2);
  for (const override of [{ ORIGIN: 'http://ui.example.test' }, { YAGURA_MASU_URL: 'https://user:pass@masu.example.test' }, { YAGURA_NISSHI_URL: 'http://nisshi.example.test' }, { YAGURA_SILENT_SECONDS: 'NaN' }, { YAGURA_SILENT_SECONDS: '0' }]) assert.throws(() => configuration({ ...env, ...override }));
});
