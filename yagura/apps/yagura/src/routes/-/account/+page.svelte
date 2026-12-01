<script lang="ts">
  import { page } from '$app/state';
  import { passkey, post } from '#lib/passkeys.ts';
  import BandStrip from '#lib/components/BandStrip.svelte';
  import Icon from '#lib/components/Icon.svelte';
  let { data } = $props();
  let name = $state(''); let busy = $state(false); let message = $state('');
  const pulseOpen = $derived(page.url.searchParams.get('pulse') !== '0');
  const passkeysOpen = $derived(page.url.searchParams.get('passkeys') !== '0');
  function hrefFor(key: string, open: boolean) {
    const query = new URLSearchParams(page.url.searchParams.toString());
    if (open) query.set(key, '0'); else query.delete(key);
    return `?${query}`;
  }
  async function add() { busy = true; message = ''; try { await passkey(true, undefined, name); } catch (error) { message = (error as Error).message; busy = false; } }
  async function remove(id: string) {
    if (!window.confirm('Remove this passkey and sign out all sessions?')) return;
    busy = true; message = '';
    try { await post('remove-passkey', { id }); window.location.assign('/login'); }
    catch (error) { message = (error as Error).message; busy = false; }
  }
</script>
<svelte:head><title>Account · yagura</title></svelte:head>
<div class="account-view">
  <BandStrip label="Pulse" open={pulseOpen} href={hrefFor('pulse', pulseOpen)}><span>Account</span></BandStrip>
  {#if pulseOpen}
    <section class="account-pulse" aria-label="Pulse">
      <h1>Account <span class="account-identity">{data.owner}</span></h1>
      <p class="account-summary"><span><Icon name="key" size={11} /> <span class="tabular muted">{data.passkeys.length}</span> passkeys</span></p>
      {#if data.passkeys.length < 2}<div class="account-attention" role="status"><span class="section-label">Needs attention</span><span class="notice"><Icon name="alert" size={11} /> only one passkey: enrol a backup</span></div>{/if}
      <p class="account-description subtle"><Icon name="lock" size={12} />Passkeys are the only way to sign in. Keep a second key as a backup. Removing a passkey signs out every session.</p>
    </section>
  {/if}
  <BandStrip label="Passkeys" open={passkeysOpen} href={hrefFor('passkeys', passkeysOpen)}><span class="tabular">{data.passkeys.length} enrolled</span><span>the only way to sign in · keep at least two</span></BandStrip>
  {#if passkeysOpen}
    <section class="passkeys-band" aria-label="Passkeys">
      <ul class="passkey-list">{#each data.passkeys as key (key.id)}<li><Icon name="key" size={14} class="subtle" /><span class="passkey-meta"><strong>{key.name}</strong><small class="subtle">added {key.createdAt}</small></span><button class="account-button" disabled={busy || data.passkeys.length <= 1} onclick={() => remove(key.id)} aria-label="Remove {key.name}" title={data.passkeys.length <= 1 ? 'Your last passkey cannot be removed' : 'Removing a passkey signs out every session'}><Icon name="trash" size={14} />Remove</button></li>{/each}</ul>
      <form class="passkey-form" onsubmit={(event) => { event.preventDefault(); void add(); }}>
        <label>Passkey name (optional)<input bind:value={name} maxlength="64" placeholder="e.g. YubiKey 5 Nano" /></label>
        <button class="account-button" type="submit" disabled={busy}><Icon name="plus" size={14} />Add passkey</button>
        {#if data.passkeys.length <= 1}<p class="subtle">Add another passkey before removing the last one.</p>{/if}
        {#if message}<p role="alert">{message}</p>{/if}
      </form>
    </section>
  {/if}
</div>
