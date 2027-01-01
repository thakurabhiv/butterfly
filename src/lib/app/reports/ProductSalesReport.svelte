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
		product_name: string;
		hsn_sac: string;
		quantity: number;
		no_of_bags: number;
		amount: string | number;
		taxable_amount: string | number;
		tax1: string | number;
		tax2: string | number;
		tax3: string | number;
		total_amount: string | number;
	};
	type Year = { label: string; value: string };
	let years: Year[] = $state([]);
	let year = $state('');
	let rows: Row[] = $state([]);
	const label = $derived(years.find((item) => item.value === year)?.label ?? 'Select Year');
	const reportRows = $derived(
		rows.map((row) => [
			row.product_name,
			row.hsn_sac,
			row.quantity,
			row.no_of_bags,
			formatAmount(Number(row.amount)),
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
			rows = await invoke<Row[]>('get_product_sales_report', { financialYear: year });
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load product report: ${error}`,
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
		title="Product-wise Sales"
		financialYear={year}
		disabled={!reportRows.length}
		columns={[
			'Product',
			'HSN',
			'Quantity',
			'Bags',
			'Amount',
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
				><Table.Head>Product</Table.Head><Table.Head>HSN</Table.Head><Table.Head
					>Quantity</Table.Head
				><Table.Head>Bags</Table.Head><Table.Head>Amount</Table.Head><Table.Head
					>Taxable Amount</Table.Head
				><Table.Head>IGST</Table.Head><Table.Head>CGST</Table.Head><Table.Head>SGST</Table.Head
				><Table.Head>Total Sales</Table.Head></Table.Row
			></Table.Header
		>
		<Table.Body
			>{#each rows as row}<Table.Row
					><Table.Cell class="font-medium">{row.product_name}</Table.Cell><Table.Cell
						>{row.hsn_sac}</Table.Cell
					><Table.Cell>{row.quantity}</Table.Cell><Table.Cell>{row.no_of_bags}</Table.Cell
					><Table.Cell>{formatAmount(Number(row.amount))}</Table.Cell><Table.Cell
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
