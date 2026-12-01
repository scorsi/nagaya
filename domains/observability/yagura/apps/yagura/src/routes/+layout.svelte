<script lang="ts">
  import './style.css';
  import { tick } from 'svelte';
  import { afterNavigate } from '$app/navigation';
  import { page } from '$app/state';
  import { post } from '#lib/passkeys.ts';
  import Icon from '#lib/components/Icon.svelte';
  import ThemeToggle from '#lib/components/ThemeToggle.svelte';

  let { data, children } = $props();
  let menuOpen = $state(false);
  let menuButton = $state<HTMLButtonElement>();
  let overview = $state<HTMLElement>();
  let busy = $state(false);
  let message = $state('');
  const publicPage = $derived(['/login', '/enroll'].includes(page.url.pathname));
  const location = $derived(page.url.pathname === '/-/account' ? 'account' : 'node state');
  const navLink = 'nav-link';

  afterNavigate(() => { menuOpen = false; message = ''; });
  async function toggleMenu() {
    menuOpen = !menuOpen;
    await tick();
    if (menuOpen) overview?.querySelector<HTMLAnchorElement>('a')?.focus();
    else menuButton?.focus({ preventScroll: true });
  }
  async function logout() {
    busy = true; message = '';
    try { await post('logout'); window.location.assign('/login'); }
    catch (error) { message = (error as Error).message; busy = false; }
  }
</script>

<svelte:window onkeydown={(event) => { if (event.key === 'Escape' && menuOpen) { event.preventDefault(); void toggleMenu(); } }} />
<div class="app-shell">
  <a class="skip-link" href="#main">Skip to content</a>
  <header class="app-header">
    {#if publicPage}
      <div class="public-header"><span class="public-brand">yagura</span><span class="subtle" lang="ja" aria-hidden="true">櫓</span><ThemeToggle /></div>
    {:else}
      <div class="header-row">
        <button type="button" class="overview-toggle" bind:this={menuButton} onclick={toggleMenu} aria-expanded={menuOpen} aria-controls={menuOpen ? 'overview' : undefined}>
          <span class="triangle" aria-hidden="true">{menuOpen ? '▾' : '▸'}</span>
          <span class="brand">yagura</span>
          <span class="location" aria-hidden="true">{location}</span>
          <span class="overview-label">{menuOpen ? 'Close' : 'Open'} overview</span>
        </button>
        <div class="header-actions">
          <a href="/-/account" aria-label="Account" aria-current={page.url.pathname === '/-/account' ? 'page' : undefined} class="account-link {navLink}"><Icon name="user" size={14} /><span class="account-user">{data.owner ?? 'Account'}</span></a>
          {#if data.owner}<button type="button" class="icon-button" onclick={logout} disabled={busy}><Icon name="logout" size={14} label="Sign out" /></button>{/if}
          <ThemeToggle />
        </div>
      </div>
    {/if}
  </header>
  {#if menuOpen && !publicPage}
    <section id="overview" class="overview" aria-label="yagura overview" bind:this={overview}>
      <div class="overview-grid">
        <section aria-label="Views">
          <h2 class="section-label">Views</h2>
          <ul class="view-list"><li><a href="/" aria-current={page.url.pathname === '/' ? 'page' : undefined}><span class="view-name">Node state</span><span class="subtle">Receive freshness and store status</span></a></li></ul>
        </section>
        <nav aria-label="Pages">
          <h2 class="section-label">Pages</h2>
          <ul><li><a href="/" class={navLink} aria-current={page.url.pathname === '/' ? 'page' : undefined}><Icon name="chart" size={13} />Node state</a></li><li><a href="/-/account" class={navLink} aria-current={page.url.pathname === '/-/account' ? 'page' : undefined}><Icon name="user" size={13} />Account</a></li></ul>
        </nav>
      </div>
    </section>
  {/if}
  <main id="main" tabindex="-1" inert={menuOpen} class="page-content" class:public-content={publicPage}>
    {#if message}<p class="shell-error" role="alert">{message}</p>{/if}
    {@render children()}
  </main>
</div>
