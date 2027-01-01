<script lang="ts">
	import { cn } from '$lib/utils';
	import { Label } from '$lib/components/ui/label';

	interface KFieldAttributes {
		label?: string;
		validationMsg?: string | undefined | null;
		mandatory?: boolean | undefined | null;
		class?: string | undefined | null;
	}

	type $$Props = KFieldAttributes;

	export let label: $$Props['label'] = '';
	export let validationMsg: $$Props['validationMsg'] = null;
	export let mandatory: $$Props['mandatory'] = false;
	let className: $$Props['class'] = null;
	export { className as class };

	$: validated = !!validationMsg;
</script>

<div class={cn('grid min-w-0', className, validated ? 'k_error' : '')}>
	<Label class="mb-1.5 h-4 justify-start text-left text-xs font-medium text-muted-foreground">
		<span>{label === '&nbsp;' ? '\u00a0' : label}</span>
		{#if mandatory}
			<span class="ml-0.5 text-destructive">*</span>
		{/if}
	</Label>
	<div class="min-w-0">
		<slot></slot>
	</div>
	<Label
		class="mt-1 min-h-3 overflow-hidden text-[0.70rem] text-destructive {validated
			? 'visible'
			: 'invisible'}"
	>
		{validationMsg ? validationMsg : '&nbsp;'}
	</Label>
</div>
