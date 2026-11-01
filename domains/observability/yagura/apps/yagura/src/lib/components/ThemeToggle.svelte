<script lang="ts">
  import { onMount } from 'svelte';
  import Icon from './Icon.svelte';
  const ORDER = ['system', 'light', 'dark'] as const;
  type Choice = typeof ORDER[number];
  const ICON = { system: 'monitor', light: 'sun', dark: 'moon' } as const;
  let choice = $state<Choice>('system');
  const next = $derived(ORDER[(ORDER.indexOf(choice) + 1) % ORDER.length]);
  onMount(() => {
    const value = document.documentElement.dataset.theme;
    choice = value === 'light' || value === 'dark' ? value : 'system';
  });
  function change() {
    choice = next;
    if (choice === 'system') delete document.documentElement.dataset.theme;
    else document.documentElement.dataset.theme = choice;
    try {
      if (choice === 'system') localStorage.removeItem('yagura-theme');
      else localStorage.setItem('yagura-theme', choice);
    } catch { /* The theme still applies when browser storage is unavailable. */ }
  }
</script>
<button type="button" class="icon-button" onclick={change} title="Theme: {choice} (switch to {next})" aria-label="Theme: {choice}. Switch to {next}">
  <Icon name={ICON[choice]} size={15} />
</button>
