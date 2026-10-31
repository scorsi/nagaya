<script lang="ts">
  import { passkey, post } from '#lib/passkeys.ts';
  let { data } = $props();
  let name = $state(''); let busy = $state(false); let message = $state('');
  async function add() { busy = true; message = ''; try { await passkey(true, undefined, name); } catch (error) { message = (error as Error).message; busy = false; } }
  async function remove(id: string) {
    if (!window.confirm('Remove this passkey and sign out all sessions?')) return;
    busy = true; message = '';
    try { await post('remove-passkey', { id }); window.location.assign('/login'); }
    catch (error) { message = (error as Error).message; busy = false; }
  }
</script>
<svelte:head><title>Passkeys · yagura</title></svelte:head>
<main id="main" tabindex="-1" class="account-page"><header class="page-heading"><div><p class="eyebrow">Account / security</p><h1>Passkeys</h1></div><a href="/">Node state</a></header>
<p>Keep a second passkey as a backup. Removing a passkey signs out every session.</p>
<ul class="passkey-list">{#each data.passkeys as key}<li><div><strong>{key.name}</strong><p class="muted">Added {key.createdAt}</p></div> <button disabled={busy || data.passkeys.length <= 1} onclick={() => remove(key.id)}>Remove {key.name}</button></li>{/each}</ul>
{#if data.passkeys.length <= 1}<p class="muted">Add another passkey before removing the last one.</p>{/if}
<p><label>Passkey name (optional) <input bind:value={name} maxlength="64" placeholder="e.g. phone" /></label></p>
<button class="primary" onclick={add} disabled={busy}>Add passkey</button>
{#if message}<p role="alert">{message}</p>{/if}
</main>
