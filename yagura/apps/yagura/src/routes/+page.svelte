<script lang="ts">
  import { onMount } from 'svelte';
  import { invalidateAll } from '$app/navigation';
  let { data } = $props();
  onMount(() => { const timer = setInterval(() => { void invalidateAll(); }, 15000); return () => clearInterval(timer); });
</script>
<svelte:head><title>Node state · yagura</title></svelte:head>
<main id="main" tabindex="-1">
  <header class="page-heading"><div><p class="eyebrow">Overview / sources</p><h1>yagura · node state</h1></div><button onclick={() => invalidateAll()}>Refresh</button></header>
  <p class="muted">Checked {data.checkedAt}. Refreshes every 15 seconds. Silent after {data.silentSeconds} seconds without a receive.</p>
  {#each data.stores as store (store.name)}
    <section aria-label={store.name} class="store-section">
      <details class="store-panel" open><summary class="store-heading"><h2>{store.name}</h2><span class="muted">{store.error ? 'Unavailable' : `${store.rows.length} nodes`}</span></summary><div class="store-content">
      {#if store.error}<p class="notice" role="status">{store.error}. Node state is unknown.</p>
      {:else if store.status}
        <p>Free disk: {store.status.diskFreeBytes} bytes · reserve: {store.status.diskReserveBytes} bytes
          {#if BigInt(store.status.diskFreeBytes) < BigInt(store.status.diskReserveBytes)}<strong class="notice"> · Below reserve</strong>{/if}</p>
        {#if store.rows.length === 0}<p>No streams reported. Node state is unknown.</p>
        {:else}<div class="scroll"><table><caption class="muted">Node delivery uses the latest receive across its known streams. Agent state is the last accepted snapshot; it can be stale when a node is silent.</caption><thead><tr><th>Node</th><th>Delivery</th><th>Last receive / newest record (UTC)</th><th>Agent snapshot</th></tr></thead><tbody>
          {#each store.rows as row (row.node)}
            <tr><td><strong class="node-name">{row.node}</strong><details class="stream-details"><summary>{row.streams.length} known {row.streams.length === 1 ? 'stream' : 'streams'}</summary><ul>
              {#each row.streams as stream}
                <li><small><code>{stream.streamId}</code><br />Ack {stream.ackedSeq}<br />Last receive: {stream.receivedAt}<br />Newest record: {stream.recordAt}</small></li>
              {/each}
            </ul></details></td><td><span class="status" class:ok={row.state === 'receiving'} class:notice={row.state !== 'receiving'}>{row.state}</span></td><td class="timestamps">{row.receivedAt}<br /><small class="muted">{row.recordAt}</small></td><td>
              {#if row.agent}<strong class="status" class:ok={!row.agent.paused} class:notice={row.agent.paused}>{row.agent.paused ? 'Paused' : 'Running'}</strong><br />Spool {row.agent.spoolBytes} / {row.agent.spoolLimitBytes} bytes<br /><small>Version {row.agent.version || 'unknown'}</small>
              {:else}Unknown (no snapshot){/if}
            </td></tr>
          {/each}
        </tbody></table></div>{/if}
      {/if}
      </div></details>
    </section>
  {/each}
</main>
