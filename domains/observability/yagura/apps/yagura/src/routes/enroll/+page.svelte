<script lang="ts">
  import { onMount } from 'svelte';
  import { passkey, post } from '#lib/passkeys.ts';
  let token = $state(''); let busy = $state(false); let message = $state(''); let name = $state('');
  let info = $state<{ owner: string; expires: string } | null>(null);
  onMount(() => {
    token = window.location.hash.slice(1); window.history.replaceState(null, '', window.location.pathname);
    if (!token) { message = 'This link has no token.'; return; }
    void post('enrollment-info', { enrollment: token }).then(value => { info = value; }).catch(error => { message = error.message; });
  });
  async function register() { busy = true; message = ''; try { await passkey(true, token, name); } catch (error) { message = (error as Error).message; busy = false; } }
</script>
<svelte:head><title>Enroll · yagura</title></svelte:head>
<main id="main" tabindex="-1" class="auth-page"><p class="eyebrow">Account / enrollment</p><h1>Register your passkey</h1>
{#if info}<p>Account: <strong>{info.owner}</strong>. Link expires {info.expires}.</p><p>Checking this link does not consume it. It is used once your passkey is registered.</p>
<p><label>Passkey name (optional) <input bind:value={name} maxlength="64" placeholder="e.g. laptop" /></label></p>
<button class="primary" onclick={register} disabled={busy}>Register a passkey</button>
{:else if !message}<p>Checking enrollment link…</p>{/if}
{#if message}<p role="alert">{message}</p>{/if}<p><a href="/login">Back to sign in</a></p></main>
