<script lang="ts">
  import { passkey } from '#lib/passkeys.ts';
  let busy = $state(false); let message = $state('');
  async function login() { busy = true; message = ''; try { await passkey(false); } catch (error) { message = (error as Error).message; busy = false; } }
</script>
<svelte:head><title>Sign in · yagura</title></svelte:head>
<main id="main" tabindex="-1" class="auth-page"><p class="eyebrow">yagura / 櫓</p><h1>yagura</h1><p>Sign in to inspect the observability stack.</p><button class="primary" onclick={login} disabled={busy}>Sign in with a passkey</button>
{#if message}<p role="alert">{message}</p>{/if}<p class="muted">First visit or lost passkeys? Run <code>yagura enroll</code> on the host.</p></main>
