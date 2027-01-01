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
		invoice_date: string | null;
		amount: string | number;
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
	const invoiceCount = $derived(rows.length);
	const taxable = $derived(rows.reduce((sum, row) => sum + Number(row.taxable_amount || 0), 0));
	const tax = $derived(
		rows.reduce(
			(sum, row) => sum + Number(row.tax1 || 0) + Number(row.tax2 || 0) + Number(row.tax3 || 0),
			0
		)
	);
	const sales = $derived(rows.reduce((sum, row) => sum + Number(row.total_amount || 0), 0));
	const monthly = $derived.by(() => {
		const groups = new Map<
			string,
			{ month: string; invoices: number; taxable: number; tax: number; sales: number }
		>();
		for (const row of rows) {
			const month = row.invoice_date
				? new Date(row.invoice_date).toLocaleDateString('en-GB', {
						month: 'short',
						year: 'numeric'
					})
				: '--';
			const item = groups.get(month) || { month, invoices: 0, taxable: 0, tax: 0, sales: 0 };
			item.invoices += 1;
			item.taxable += Number(row.taxable_amount || 0);
			item.tax += Number(row.tax1 || 0) + Number(row.tax2 || 0) + Number(row.tax3 || 0);
			item.sales += Number(row.total_amount || 0);
			groups.set(month, item);
		}
		return Array.from(groups.values());
	});
	const reportRows = $derived(
		monthly.map((item) => [
			item.month,
			item.invoices,
			formatAmount(item.taxable),
			formatAmount(item.tax),
			formatAmount(item.sales)
		])
	);

	async function load() {
		if (!year) return;
		try {
			rows = await invoke<Row[]>('get_sales_register', { financialYear: year });
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load sales summary: ${error}`,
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
			<Select.Content>
				{#each years as item}<Select.Item value={item.value} label={item.label}
						>{item.label}</Select.Item
					>{/each}
			</Select.Content>
		</Select.Root>
	</KField>
	<ReportActions
		title="Sales Summary"
		financialYear={year}
		disabled={!reportRows.length}
		columns={['Month', 'Invoices', 'Taxable Amount', 'Tax Collected', 'Total Sales']}
		rows={reportRows}
		summary={[
			{ label: 'Invoices', value: invoiceCount },
			{ label: 'Taxable Amount', value: formatAmount(taxable) },
			{ label: 'Tax Collected', value: formatAmount(tax) },
			{ label: 'Total Sales', value: formatAmount(sales) }
		]}
	/>
	<div class="my-4 grid gap-3 sm:grid-cols-4">
		{#each [['Invoices', invoiceCount, ''], ['Taxable Amount', formatAmount(taxable), ''], ['Tax Collected', formatAmount(tax), 'text-amber-500'], ['Total Sales', formatAmount(sales), 'text-emerald-500']] as [name, value, color]}
			<div class="rounded-lg border bg-card p-4">
				<div class="text-xs uppercase tracking-wide text-muted-foreground">{name}</div>
				<div class="mt-1 text-2xl font-bold {color}">{value}</div>
			</div>
		{/each}
	</div>
	<Table.Root>
		<Table.Header
			><Table.Row
				><Table.Head>Month</Table.Head><Table.Head>Invoices</Table.Head><Table.Head
					>Taxable Amount</Table.Head
				><Table.Head>Tax</Table.Head><Table.Head>Total Sales</Table.Head></Table.Row
			></Table.Header
		>
		<Table.Body>
			{#each monthly as item}
				<Table.Row
					><Table.Cell>{item.month}</Table.Cell><Table.Cell>{item.invoices}</Table.Cell><Table.Cell
						>{formatAmount(item.taxable)}</Table.Cell
					><Table.Cell>{formatAmount(item.tax)}</Table.Cell><Table.Cell class="font-semibold"
						>{formatAmount(item.sales)}</Table.Cell
					></Table.Row
				>
			{/each}
		</Table.Body>
	</Table.Root>
</div>
