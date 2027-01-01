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
		vendor_name: string;
		vendor_state: string;
		amount: string | number;
		taxable_amount: string | number | null;
		tax1: string | number | null;
		tax2: string | number | null;
		tax3: string | number | null;
		total_amount: string | number | null;
	};
	type Group = Row & { invoices: number };
	type Year = { label: string; value: string };

	let years: Year[] = $state([]);
	let year = $state('');
	let rows: Row[] = $state([]);
	const label = $derived(years.find((item) => item.value === year)?.label ?? 'Select Year');
	const groups = $derived.by(() => {
		const data = new Map<string, Group>();
		for (const row of rows) {
			const key = `${row.vendor_name}|${row.vendor_state}`;
			const item = data.get(key) || {
				...row,
				invoices: 0,
				amount: 0,
				taxable_amount: 0,
				tax1: 0,
				tax2: 0,
				tax3: 0,
				total_amount: 0
			};
			item.invoices += 1;
			item.amount = Number(item.amount) + Number(row.amount || 0);
			item.taxable_amount = Number(item.taxable_amount) + Number(row.taxable_amount || 0);
			item.tax1 = Number(item.tax1) + Number(row.tax1 || 0);
			item.tax2 = Number(item.tax2) + Number(row.tax2 || 0);
			item.tax3 = Number(item.tax3) + Number(row.tax3 || 0);
			item.total_amount = Number(item.total_amount) + Number(row.total_amount || 0);
			data.set(key, item);
		}
		return Array.from(data.values()).sort(
			(a, b) => Number(b.total_amount) - Number(a.total_amount)
		);
	});
	const reportRows = $derived(
		groups.map((row) => [
			row.vendor_name,
			row.vendor_state,
			row.invoices,
			formatAmount(Number(row.taxable_amount)),
			formatAmount(Number(row.tax1)),
			formatAmount(Number(row.tax2)),
			formatAmount(Number(row.tax3)),
			formatAmount(Number(row.total_amount))
		])
	);

	async function load() {
		if (!year) return;
		try {
			rows = await invoke<Row[]>('get_sales_register', { financialYear: year });
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load vendor report: ${error}`,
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
		title="Vendor-wise Sales"
		financialYear={year}
		disabled={!reportRows.length}
		columns={[
			'Vendor',
			'State',
			'Invoices',
			'Taxable Amount',
			'IGST',
			'CGST',
			'SGST',
			'Total Sales'
		]}
		rows={reportRows}
	/>
	<Table.Root class="mt-4">
		<Table.Header
			><Table.Row
				><Table.Head>Vendor</Table.Head><Table.Head>State</Table.Head><Table.Head
					>Invoices</Table.Head
				><Table.Head>Taxable Amount</Table.Head><Table.Head>IGST</Table.Head><Table.Head
					>CGST</Table.Head
				><Table.Head>SGST</Table.Head><Table.Head>Total Sales</Table.Head></Table.Row
			></Table.Header
		>
		<Table.Body
			>{#each groups as row}<Table.Row
					><Table.Cell class="font-medium">{row.vendor_name}</Table.Cell><Table.Cell
						>{row.vendor_state}</Table.Cell
					><Table.Cell>{row.invoices}</Table.Cell><Table.Cell
						>{formatAmount(Number(row.taxable_amount))}</Table.Cell
					><Table.Cell>{formatAmount(Number(row.tax1))}</Table.Cell><Table.Cell
						>{formatAmount(Number(row.tax2))}</Table.Cell
					><Table.Cell>{formatAmount(Number(row.tax3))}</Table.Cell><Table.Cell
						class="font-semibold">{formatAmount(Number(row.total_amount))}</Table.Cell
					></Table.Row
				>{/each}</Table.Body
		>
	</Table.Root>
</div>
