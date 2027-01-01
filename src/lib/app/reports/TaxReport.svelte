<script lang="ts">
	import { onMount } from 'svelte';
	import { invoke } from '@tauri-apps/api/core';
	import * as Select from '$lib/components/ui/select';
	import * as Table from '$lib/components/ui/table';
	import ReportActions from '$lib/components/custom/ReportActions.svelte';
	import KField from '$lib/components/custom/KField.svelte';
	import { formatAmount } from '$lib/utils/common';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';

	type Row = {
		taxable_amount: string | number | null;
		tax1: string | number | null;
		tax2: string | number | null;
		tax3: string | number | null;
		total_amount: string | number | null;
	};
	type Year = { label: string; value: string };
	let years: Year[] = $state([]);
	let year = $state('');
	let rows: Row[] = $state([]);
	const label = $derived(years.find((item) => item.value === year)?.label ?? 'Select Year');
	const taxable = $derived(rows.reduce((sum, row) => sum + Number(row.taxable_amount || 0), 0));
	const taxes = $derived([
		{ name: 'IGST', amount: rows.reduce((sum, row) => sum + Number(row.tax1 || 0), 0) },
		{ name: 'CGST', amount: rows.reduce((sum, row) => sum + Number(row.tax2 || 0), 0) },
		{ name: 'SGST', amount: rows.reduce((sum, row) => sum + Number(row.tax3 || 0), 0) }
	]);
	const totalTax = $derived(taxes.reduce((sum, item) => sum + item.amount, 0));
	const sales = $derived(rows.reduce((sum, row) => sum + Number(row.total_amount || 0), 0));
	const reportRows = $derived(
		taxes.map((item) => [
			item.name,
			formatAmount(item.amount),
			totalTax ? `${((item.amount / totalTax) * 100).toFixed(2)}%` : '0.00%'
		])
	);

	async function load() {
		if (!year) return;
		try {
			rows = await invoke<Row[]>('get_sales_register', { financialYear: year });
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load tax report: ${error}`,
				type: ToastMessageType.ERROR
			});
		}
	}
	async function setup() {
		try {
			const data = await invoke<{ financial_year: string }[]>('get_all_financial_year');
			years = data.map(({ financial_year }) => ({ label: financial_year, value: financial_year }));
			year = (await invoke<string>('get_current_fy')) || years[0]?.value || '';
			await load();
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load financial years: ${error}`,
				type: ToastMessageType.ERROR
			});
		}
	}
	onMount(setup);
</script>

<div class="h-full overflow-auto p-4">
	<KField label="Financial Year" class="w-44">
		<Select.Root
			type="single"
			value={year}
			onValueChange={(value) => value && ((year = value), load())}
		>
			<Select.Trigger class="h-8 px-2">{label}</Select.Trigger>
			<Select.Content
				>{#each years as item}<Select.Item value={item.value} label={item.label}
						>{item.label}</Select.Item
					>{/each}</Select.Content
			>
		</Select.Root>
	</KField>
	<ReportActions
		title="GST Tax Report"
		financialYear={year}
		disabled={totalTax <= 0}
		columns={['Tax Component', 'Amount', 'Share of Total Tax']}
		rows={reportRows}
		summary={[
			{ label: 'Taxable Amount', value: formatAmount(taxable) },
			{ label: 'Total Tax', value: formatAmount(totalTax) },
			{ label: 'Sales Including Tax', value: formatAmount(sales) }
		]}
	/>
	<div class="my-4 grid gap-3 sm:grid-cols-3">
		<div class="rounded-lg border bg-card p-4">
			<div class="text-xs uppercase tracking-wide text-muted-foreground">Taxable Amount</div>
			<div class="mt-1 text-2xl font-bold">{formatAmount(taxable)}</div>
		</div>
		<div class="rounded-lg border bg-card p-4">
			<div class="text-xs uppercase tracking-wide text-muted-foreground">Total Tax</div>
			<div class="mt-1 text-2xl font-bold text-amber-500">{formatAmount(totalTax)}</div>
		</div>
		<div class="rounded-lg border bg-card p-4">
			<div class="text-xs uppercase tracking-wide text-muted-foreground">Sales Including Tax</div>
			<div class="mt-1 text-2xl font-bold text-emerald-500">{formatAmount(sales)}</div>
		</div>
	</div>
	<Table.Root>
		<Table.Header
			><Table.Row
				><Table.Head>Tax Component</Table.Head><Table.Head>Amount</Table.Head><Table.Head
					>Share of Total Tax</Table.Head
				></Table.Row
			></Table.Header
		>
		<Table.Body>
			{#each taxes as item}
				<Table.Row
					><Table.Cell class="font-medium">{item.name}</Table.Cell><Table.Cell
						>{formatAmount(item.amount)}</Table.Cell
					><Table.Cell
						>{totalTax ? `${((item.amount / totalTax) * 100).toFixed(2)}%` : '0.00%'}</Table.Cell
					></Table.Row
				>
			{/each}
			<Table.Row class="font-bold"
				><Table.Cell>Total</Table.Cell><Table.Cell>{formatAmount(totalTax)}</Table.Cell><Table.Cell
					>100.00%</Table.Cell
				></Table.Row
			>
		</Table.Body>
	</Table.Root>
</div>
