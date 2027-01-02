<script lang="ts">
	import { invoke } from '@tauri-apps/api/core';
	import Search from 'lucide-svelte/icons/search';
	import { tick } from 'svelte';

	import { APP_NAVIGATION_STATE } from '$lib/app/state.svelte';
	import { Button } from '$lib/components/ui/button';
	import Input from '$lib/components/ui/input/input.svelte';
	import * as AlertDialog from '$lib/components/ui/alert-dialog';

	type QuickJumpResult = {
		label: string;
		detail: string;
		description?: string;
		target: string;
		context?: Record<string, unknown>;
	};

	let { open = $bindable(false) }: { open?: boolean } = $props();
	let query = $state('');
	let results = $state<QuickJumpResult[]>([]);
	let activeIndex = $state(-1);
	let searchInput: Input;
	let requestId = 0;

	const defaultResults: QuickJumpResult[] = [
		{ label: 'Dashboard', detail: 'Workspace', target: 'dashboard' },
		{ label: 'New sales invoice', detail: 'Transaction', target: 'sales-invoice' },
		{ label: 'Customer master', detail: 'Master', target: 'customer-master' }
	];

	const visibleResults = $derived(query.trim() ? results : defaultResults);

	const search = async (value: string) => {
		query = value;
		activeIndex = -1;
		const request = ++requestId;

		if (!value.trim()) {
			results = [];
			return;
		}

		try {
			const [allCustomers, products, invoices] = await Promise.all([
				invoke<any[]>('find_all_vendors'),
				invoke<any[]>('find_products', { query: value }),
				invoke<any[]>('find_sales_invoice_number', { query: value })
			]);
			if (request !== requestId) return;

			const normalized = value.toLowerCase();
			const customers = allCustomers.filter((item) =>
				String(item.vendor_name ?? '').toLowerCase().includes(normalized)
			);
			const customerNames = new Map(
				allCustomers.map((item) => [String(item.vendor_id), String(item.vendor_name ?? '')])
			);
			results = [
				...customers
					.slice(0, 4)
					.map((item) => ({
						label: item.vendor_name,
						detail: 'Customer',
						description: [item.phone_number, item.vgstin].filter(Boolean).join(' · ') || 'Customer record',
						target: 'customer-master',
						context: { vendor: item }
					})),
				...products
					.filter((item) => String(item.short_name ?? '').toLowerCase().includes(normalized))
					.slice(0, 4)
					.map((item) => ({
						label: item.short_name,
						detail: 'Product',
						description: [
							item.hsn_sac ? `HSN ${item.hsn_sac}` : '',
							item.price ? `₹${item.price}` : ''
						]
							.filter(Boolean)
							.join(' · ') || 'Product record',
						target: 'product-master',
						context: { product: item }
					})),
				...invoices
					.filter((item) => String(item.invoice_number ?? '').toLowerCase().includes(normalized))
					.slice(0, 4)
					.map((item) => ({
						label: item.invoice_number,
						detail: 'Sales invoice',
						description: [
							customerNames.get(String(item.vendor_id)) ?? '',
							item.invoice_date,
							item.total_amount ? `₹${item.total_amount}` : ''
						]
							.filter(Boolean)
							.join(' · ') || 'Sales invoice',
						target: 'sales-invoice',
						context: { invoice: item }
					}))
			].slice(0, 10);
		} catch {
			if (request === requestId) results = [];
		}
	};

	const selectResult = (result: QuickJumpResult) => {
		console.log('Selecting result:', result);
		open = false;
		query = '';
		results = [];
		activeIndex = -1;
		// Wait for the activating key event to finish before mounting the destination.
		window.setTimeout(() => {
			APP_NAVIGATION_STATE.goTo?.(result.target, result.context);
		}, 0);
	};

	const handleKeydown = (event: KeyboardEvent) => {
		if (!visibleResults.length) return;

		if (event.key === 'ArrowDown') {
			event.preventDefault();
			activeIndex = (activeIndex + 1) % visibleResults.length;
		} else if (event.key === 'ArrowUp') {
			event.preventDefault();
			activeIndex = activeIndex <= 0 ? visibleResults.length - 1 : activeIndex - 1;
		} else if (event.key === 'Enter' && activeIndex >= 0) {
			event.preventDefault();
			event.stopPropagation();
			selectResult(visibleResults[activeIndex]);
		}
	};

	const handleGlobalKeydown = (event: KeyboardEvent) => {
		if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
			event.preventDefault();
			open = true;
		}
	};

	const focusSearch = async () => {
		await tick();
		await tick();
		searchInput?.focus();
	};

	$effect(() => {
		if (!open) return;
		void focusSearch();
	});
</script>

<svelte:window onkeydown={handleGlobalKeydown} />

<AlertDialog.Root
	open={open}
	onOpenChange={(value) => {
		open = value;
		if (value) void focusSearch();
	}}
>
	<AlertDialog.Trigger>
		<Button
			variant="ghost"
			size="icon"
			class="h-9 w-9"
			aria-label="Quick jump"
			title="Quick jump (Ctrl/Cmd+K)"
		>
			<Search class="size-4" />
		</Button>
	</AlertDialog.Trigger>
	<AlertDialog.Content class="max-w-lg">
		<AlertDialog.Header>
			<AlertDialog.Title>Quick jump</AlertDialog.Title>
			<AlertDialog.Description>
				Search customers, products, invoices, or jump to a workspace.
			</AlertDialog.Description>
		</AlertDialog.Header>
		<Input
			bind:this={searchInput}
			autofocus
			value={query}
			placeholder="Search customers, products, invoices..."
			aria-controls="quick-jump-results"
			oninput={(event) => void search((event.currentTarget as HTMLInputElement).value)}
			onkeydown={handleKeydown}
		/>
		<div id="quick-jump-results" class="max-h-64 overflow-auto border" aria-live="polite" role="listbox">
			{#if visibleResults.length}
				{#each visibleResults as result, index}
					<button
						type="button"
						class:bg-accent={index === activeIndex}
						class="flex w-full items-center justify-between gap-4 px-3 py-2 text-left text-sm hover:bg-accent"
						role="option"
						aria-selected={index === activeIndex}
						onclick={() => selectResult(result)}
					>
						<span class="min-w-0">
							<span class="block truncate">{result.label}</span>
							<span class="block truncate text-xs text-muted-foreground">
								{result.description}
							</span>
						</span>
						<span class="shrink-0 text-xs text-muted-foreground">{result.detail}</span>
					</button>
				{/each}
			{:else if query}
				<p class="px-3 py-4 text-sm text-muted-foreground">No matching records.</p>
			{/if}
		</div>
		<AlertDialog.Footer>
			<AlertDialog.Cancel>Close</AlertDialog.Cancel>
		</AlertDialog.Footer>
	</AlertDialog.Content>
</AlertDialog.Root>
