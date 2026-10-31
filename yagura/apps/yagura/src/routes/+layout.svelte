<script lang="ts">
  import './style.css';
  import { onMount, tick } from 'svelte';
  import { afterNavigate } from '$app/navigation';
  import { page } from '$app/state';
  import { post } from '#lib/passkeys.ts';

  let { children } = $props();
  let menuOpen = $state(false);
  let menuButton: HTMLButtonElement;
  let navigation = $state<HTMLElement>();
  let theme = $state('system');
  let busy = $state(false);
  let message = $state('');
  const publicPage = $derived(['/login', '/enroll'].includes(page.url.pathname));
  const location = $derived(page.url.pathname === '/' ? 'node state' : page.url.pathname === '/passkeys' ? 'passkeys' : page.url.pathname === '/enroll' ? 'enrollment' : 'sign in');

  onMount(() => { theme = document.documentElement.dataset.theme ?? 'system'; });
  afterNavigate(() => { menuOpen = false; message = ''; });
  $effect(() => {
    if (!menuOpen) return;
    const previous = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => { document.body.style.overflow = previous; };
  });
  async function toggleMenu() {
    menuOpen = !menuOpen;
    await tick();
    if (menuOpen) navigation?.querySelector<HTMLAnchorElement>('a')?.focus();
    else menuButton.focus({ preventScroll: true });
  }
  function changeTheme() {
    if (theme === 'system') delete document.documentElement.dataset.theme;
    else document.documentElement.dataset.theme = theme;
    try {
      if (theme === 'system') localStorage.removeItem('yagura-theme');
      else localStorage.setItem('yagura-theme', theme);
    } catch { /* The chosen theme still applies when browser storage is unavailable. */ }
  }
  async function logout() {
    busy = true; message = '';
    try { await post('logout'); window.location.assign('/login'); }
    catch (error) { message = (error as Error).message; busy = false; }
  }
</script>

<svelte:window onkeydown={(event) => { if (event.key === 'Escape' && menuOpen) { event.preventDefault(); void toggleMenu(); } }} />
<a class="skip-link" href="#main">Skip to content</a>
<header class="app-header">
  <button class="brand quiet" bind:this={menuButton} onclick={toggleMenu} aria-expanded={menuOpen} aria-controls="navigation" aria-label={menuOpen ? 'Close navigation' : 'Open navigation'}>
    <span aria-hidden="true">{menuOpen ? '▾' : '▸'}</span> yagura
  </button>
  <span class="location">{location}</span>
  <div class="header-actions">
    {#if !publicPage}<a href="/passkeys" aria-current={page.url.pathname === '/passkeys' ? 'page' : undefined}>Passkeys</a><button class="quiet" onclick={logout} disabled={busy}>Sign out</button>{/if}
    <label class="theme-label"><span class="sr-only">Theme</span><select aria-label="Theme" bind:value={theme} onchange={changeTheme}><option value="system">System</option><option value="light">Light</option><option value="dark">Dark</option></select></label>
  </div>
</header>
{#if menuOpen}
  <nav id="navigation" class="navigation" aria-label="yagura navigation" bind:this={navigation}>
    <div class="navigation-intro"><p class="eyebrow">yagura / 櫓</p><h2>Observability</h2><p class="muted">Node delivery, agent snapshots and store status.</p></div>
    <section aria-label="Pages"><h2 class="eyebrow">Pages</h2>
      {#if publicPage}<a href="/login">Sign in <span>Use your passkey</span></a>
      {:else}<a href="/" aria-current={page.url.pathname === '/' ? 'page' : undefined}>Node state <span>Receive freshness and sources</span></a><a href="/passkeys" aria-current={page.url.pathname === '/passkeys' ? 'page' : undefined}>Passkeys <span>Manage your security keys</span></a>{/if}
    </section>
    <p class="navigation-hint muted">Press <kbd>Esc</kbd> to return to your page.</p>
  </nav>
{/if}
<div inert={menuOpen} class="page-content">
  {#if message}<p class="shell-error" role="alert">{message}</p>{/if}
  {@render children()}
</div>
