<script lang="ts" module>
	/** Stroke icons on a 24×24 grid. Add a path here rather than pulling an icon set. */
	const PATHS = {
		sun: 'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8z M12 2v2 M12 20v2 M4.9 4.9l1.4 1.4 M17.7 17.7l1.4 1.4 M2 12h2 M20 12h2 M4.9 19.1l1.4-1.4 M17.7 6.3l1.4-1.4',
		moon: 'M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z',
		monitor: 'M3 4h18v12H3z M8 20h8 M12 16v4',
		key: 'M14.5 4a5.5 5.5 0 1 1-4.6 8.5L4 18.4V21h3v-2h2v-2h2l1.4-1.4A5.5 5.5 0 0 1 14.5 4z M16 8h.01',
		user: 'M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8z M5 21a7 7 0 0 1 14 0',
		logout: 'M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4 M16 17l5-5-5-5 M21 12H9',
		lock: 'M6 11h12v10H6z M8 11V7a4 4 0 0 1 8 0v4',
		chart: 'M4 20V11 M10 20V5 M16 20v-6 M21 20H3',
		alert: 'M12 3l10 18H2z M12 10v4 M12 17h.01',
		plus: 'M12 5v14 M5 12h14',
		trash: 'M4 7h16 M9 7V4h6v3 M6 7l1 13h10l1-13'
	} as const;

	export type IconName = keyof typeof PATHS;
</script>

<script lang="ts">
	let {
		name,
		size = 16,
		label,
		class: klass = ''
	}: { name: IconName; size?: number; label?: string; class?: string } = $props();
</script>

<svg
	width={size}
	height={size}
	viewBox="0 0 24 24"
	fill="none"
	stroke="currentColor"
	stroke-width="1.75"
	stroke-linecap="round"
	stroke-linejoin="round"
	class="inline-block shrink-0 {klass}"
	role={label ? 'img' : undefined}
	aria-label={label}
	aria-hidden={label ? undefined : 'true'}
	focusable="false"
>
	<path d={PATHS[name]} />
</svg>
