<script lang="ts">
	import { onMount } from 'svelte';
	import { invoke } from '@tauri-apps/api/core';

	import * as Sheet from '$lib/components/ui/sheet';
	import * as Select from '$lib/components/ui/select';
	import * as Table from '$lib/components/ui/table';
	import ReportActions from '$lib/components/custom/ReportActions.svelte';
	import KField from '$lib/components/custom/KField.svelte';
	import { Button } from '$lib/components/ui/button';
	import { Input } from '$lib/components/ui/input';
	import { ScrollArea } from '$lib/components/ui/scroll-area';
	import {
		arrayToBlob,
		blobToGrayscaleBase64,
		formatAmount,
		formatDate
	} from '$lib/utils/common';
	import { TOAST_UPDATES, ToastMessageType } from '$lib/utils/stores';
	import { APP_NAVIGATION_STATE } from '$lib/app/state.svelte';

	type FinancialYear = { label: string; value: string };
	type SortKey =
		| 'invoice_number'
		| 'invoice_date'
		| 'vendor_name'
		| 'amount'
		| 'taxable_amount'
		| 'total_amount';
	type SortDirection = 'asc' | 'desc';

	type SalesRegisterRow = {
		invoice_id: number;
		invoice_number: string;
		invoice_date: string | null;
		financial_year: string;
		vendor_name: string;
		vendor_state: string;
		amount: string | number;
		pkg_charges: string | number | null;
		taxable_amount: string | number | null;
		tax1: string | number | null;
		tax2: string | number | null;
		tax3: string | number | null;
		total_amount: string | number | null;
	};

	type InvoiceDetail = {
		short_name: string;
		quantity: string | number;
		unit: string | null;
		price_per_unit: string | number;
		amount: string | number;
		total_amount: string | number | null;
	};

	type GroupTotal = { label: string; invoices: number; amount: number; tax: number };

	const pageSize = 25;

	let financialYears: FinancialYear[] = $state([]);
	let financialYear = $state('');
	let rows: SalesRegisterRow[] = $state([]);
	let loading = $state(false);
	let dateFrom = $state('');
	let dateTo = $state('');
	let searchQuery = $state('');
	let vendorFilter = $state('all');
	let sortKey = $state<SortKey>('invoice_date');
	let sortDirection = $state<SortDirection>('asc');
	let currentPage = $state(1);
	let branchOwnerName = $state('Butterfly');
	let branchOwnerIcon = $state<string | null>(null);

	let selectedInvoice: SalesRegisterRow | null = $state(null);
	let invoiceDetails: InvoiceDetail[] = $state([]);
	let invoiceDetailDialog = $state(false);
	let invoiceDetailLoading = $state(false);

	const selectedYearLabel = $derived(
		financialYears.find((year) => year.value === financialYear)?.label ?? 'Select Year'
	);
	const vendors = $derived(
		Array.from(new Set(rows.map((row) => row.vendor_name))).sort((a, b) => a.localeCompare(b))
	);
	const filteredRows = $derived.by(() => {
		const query = searchQuery.trim().toLowerCase();
		const from = dateFrom ? new Date(`${dateFrom}T00:00:00`).getTime() : -Infinity;
		const to = dateTo ? new Date(`${dateTo}T23:59:59`).getTime() : Infinity;

		return rows.filter((row) => {
			const invoiceTime = row.invoice_date ? new Date(row.invoice_date).getTime() : 0;
			const matchesSearch =
				!query ||
				row.invoice_number.toLowerCase().includes(query) ||
				row.vendor_name.toLowerCase().includes(query);
			const matchesVendor = vendorFilter === 'all' || row.vendor_name === vendorFilter;
			return matchesSearch && matchesVendor && invoiceTime >= from && invoiceTime <= to;
		});
	});
	const sortedRows = $derived.by(() => {
		return [...filteredRows].sort((left, right) => {
			let comparison = 0;
			if (sortKey === 'invoice_date') {
				comparison =
					new Date(left.invoice_date || 0).getTime() - new Date(right.invoice_date || 0).getTime();
			} else if (
				sortKey === 'amount' ||
				sortKey === 'taxable_amount' ||
				sortKey === 'total_amount'
			) {
				comparison = Number(left[sortKey] || 0) - Number(right[sortKey] || 0);
			} else {
				comparison = String(left[sortKey]).localeCompare(String(right[sortKey]));
			}
			return sortDirection === 'asc' ? comparison : -comparison;
		});
	});
	const totalPages = $derived(Math.max(1, Math.ceil(sortedRows.length / pageSize)));
	const pagedRows = $derived(
		sortedRows.slice((currentPage - 1) * pageSize, currentPage * pageSize)
	);
	const totalInvoices = $derived(filteredRows.length);
	const totalSales = $derived(
		filteredRows.reduce((total, row) => total + Number(row.total_amount || 0), 0)
	);
	const totalTax = $derived(
		filteredRows.reduce(
			(total, row) => total + Number(row.tax1 || 0) + Number(row.tax2 || 0) + Number(row.tax3 || 0),
			0
		)
	);
	const totalTaxable = $derived(
		filteredRows.reduce((total, row) => total + Number(row.taxable_amount || 0), 0)
	);
	const vendorTotals = $derived.by(() => groupRows(filteredRows, (row) => row.vendor_name));
	const monthTotals = $derived.by(() =>
		groupRows(filteredRows, (row) => {
			if (!row.invoice_date) return '--';
			return new Date(row.invoice_date).toLocaleDateString('en-GB', {
				month: 'short',
				year: 'numeric'
			});
		})
	);
	const activeFilterLabel = $derived(
		[
			`FY ${selectedYearLabel}`,
			dateFrom ? `From ${dateFrom}` : '',
			dateTo ? `To ${dateTo}` : '',
			vendorFilter !== 'all' ? `Vendor ${vendorFilter}` : '',
			searchQuery ? `Search ${searchQuery}` : ''
		]
			.filter(Boolean)
			.join(' | ')
	);
	const reportRows = $derived(
		filteredRows.map((row) => [
			row.invoice_number,
			row.invoice_date ? formatDate(new Date(row.invoice_date)) : '--',
			row.vendor_name,
			row.vendor_state,
			formatAmount(Number(row.amount || 0)),
			formatAmount(Number(row.pkg_charges || 0)),
			formatAmount(Number(row.taxable_amount || 0)),
			formatAmount(Number(row.tax1 || 0)),
			formatAmount(Number(row.tax2 || 0)),
			formatAmount(Number(row.tax3 || 0)),
			formatAmount(Number(row.total_amount || 0))
		])
	);
	const salesRegisterPdfData = $derived({
		company_name: branchOwnerName,
		icon: branchOwnerIcon,
		financial_year: financialYear,
		filters: activeFilterLabel,
		generated_at: new Date().toLocaleString('en-GB'),
		summary: {
			invoice_count: totalInvoices,
			taxable_amount: totalTaxable,
			tax_collected: totalTax,
			total_sales: totalSales
		},
		vendor_totals: vendorTotals,
		month_totals: monthTotals,
		rows: filteredRows.map((row) => ({
			invoice_number: row.invoice_number,
			invoice_date: row.invoice_date ? formatDate(new Date(row.invoice_date)) : '--',
			vendor_name: row.vendor_name,
			vendor_state: row.vendor_state,
			amount: Number(row.amount || 0),
			pkg_charges: Number(row.pkg_charges || 0),
			taxable_amount: Number(row.taxable_amount || 0),
			tax1: Number(row.tax1 || 0),
			tax2: Number(row.tax2 || 0),
			tax3: Number(row.tax3 || 0),
			total_amount: Number(row.total_amount || 0)
		}))
	});

	function groupRows(source: SalesRegisterRow[], getLabel: (row: SalesRegisterRow) => string) {
		const groups = new Map<string, GroupTotal>();
		for (const row of source) {
			const label = getLabel(row);
			const current = groups.get(label) || { label, invoices: 0, amount: 0, tax: 0 };
			current.invoices += 1;
			current.amount += Number(row.total_amount || 0);
			current.tax += Number(row.tax1 || 0) + Number(row.tax2 || 0) + Number(row.tax3 || 0);
			groups.set(label, current);
		}
		return Array.from(groups.values()).sort((a, b) => b.amount - a.amount);
	}

	function resetPage() {
		currentPage = 1;
	}

	function sortBy(key: SortKey) {
		if (sortKey === key) {
			sortDirection = sortDirection === 'asc' ? 'desc' : 'asc';
		} else {
			sortKey = key;
			sortDirection = 'asc';
		}
	}

	function clearFilters() {
		dateFrom = '';
		dateTo = '';
		searchQuery = '';
		vendorFilter = 'all';
		resetPage();
	}

	async function loadReport() {
		if (!financialYear) {
			rows = [];
			return;
		}

		loading = true;
		try {
			rows = await invoke<SalesRegisterRow[]>('get_sales_register', { financialYear });
			resetPage();
		} catch (error) {
			rows = [];
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load sales register: ${error}`,
				type: ToastMessageType.ERROR
			});
		} finally {
			loading = false;
		}
	}

	async function loadFinancialYears() {
		try {
			const years =
				await invoke<{ id: number; financial_year: string }[]>('get_all_financial_year');
			financialYears = years.map(({ financial_year }) => ({
				label: financial_year,
				value: financial_year
			}));
			const requestedYear = APP_NAVIGATION_STATE.context?.financialYear;
			const matchingRequestedYear =
				typeof requestedYear === 'string' &&
				financialYears.some((year) => year.value === requestedYear)
					? requestedYear
					: undefined;
			financialYear =
				matchingRequestedYear ||
				(await invoke<string>('get_current_fy')) ||
				financialYears[0]?.value ||
				'';
			APP_NAVIGATION_STATE.context = null;
			const owners = await invoke<{ legal_business_name?: string; icon?: number[] | null }[]>(
				'find_all_branch_owner_details'
			);
			branchOwnerName = owners[0]?.legal_business_name?.trim() || branchOwnerName;
			branchOwnerIcon = owners[0]?.icon?.length
				? await blobToGrayscaleBase64(arrayToBlob(owners[0].icon, 'image/*'), true)
				: null;
			await loadReport();
		} catch (error) {
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load sales register setup: ${error}`,
				type: ToastMessageType.ERROR
			});
		}
	}

	async function openInvoice(row: SalesRegisterRow) {
		selectedInvoice = row;
		invoiceDetails = [];
		invoiceDetailDialog = true;
		invoiceDetailLoading = true;
		try {
			const matches = await invoke<any[]>('find_sales_invoice_number', {
				query: row.invoice_number
			});
			const summary = matches.find((item) => item.invoice_id === row.invoice_id) || matches[0];
			if (!summary) throw new Error('Invoice details were not found');
			const result = await invoke<[unknown, unknown, unknown, InvoiceDetail[]]>(
				'get_invoice_with_details',
				{ invoiceSummary: summary }
			);
			invoiceDetails = result[3] || [];
		} catch (error) {
			invoiceDetailDialog = false;
			TOAST_UPDATES.set({
				title: 'Error',
				description: `Unable to load invoice details: ${error}`,
				type: ToastMessageType.ERROR
			});
		} finally {
			invoiceDetailLoading = false;
		}
	}

	function onFinancialYearChange(value: string) {
		financialYear = value;
		loadReport();
	}

	onMount(loadFinancialYears);
</script>

<div class="grid h-full grid-flow-row grid-rows-[auto_1fr]">
	<div class="border-b px-4 py-3">
		<div class="flex flex-wrap items-end gap-3">
			<KField label="Financial Year" class="w-44">
				<Select.Root
					type="single"
					value={financialYear}
					onValueChange={(value) => value && onFinancialYearChange(value)}
				>
					<Select.Trigger class="h-8 px-2">{selectedYearLabel}</Select.Trigger>
					<Select.Content>
						{#each financialYears as year}
							<Select.Item value={year.value} label={year.label}>{year.label}</Select.Item>
						{/each}
					</Select.Content>
				</Select.Root>
			</KField>
			<KField label="From" class="w-36">
				<Input type="date" bind:value={dateFrom} onchange={resetPage} class="h-8 px-2" />
			</KField>
			<KField label="To" class="w-36">
				<Input type="date" bind:value={dateTo} onchange={resetPage} class="h-8 px-2" />
			</KField>
			<KField label="Vendor" class="w-52">
				<Select.Root
					type="single"
					value={vendorFilter}
					onValueChange={(value) => {
						vendorFilter = value || 'all';
						resetPage();
					}}
				>
					<Select.Trigger class="h-8 px-2"
						>{vendorFilter === 'all' ? 'All Vendors' : vendorFilter}</Select.Trigger
					>
					<Select.Content>
						<Select.Item value="all" label="All Vendors">All Vendors</Select.Item>
						{#each vendors as vendor}
							<Select.Item value={vendor} label={vendor}>{vendor}</Select.Item>
						{/each}
					</Select.Content>
				</Select.Root>
			</KField>
			<KField label="Search" class="w-52">
				<Input
					placeholder="Invoice or vendor"
					bind:value={searchQuery}
					oninput={resetPage}
					class="h-8 px-2"
				/>
			</KField>
			<Button variant="secondary" class="mb-[21px] h-8 self-end px-3" onclick={clearFilters}
				>Clear</Button
			>
		</div>
		<ReportActions
			title="Sales Register"
			{financialYear}
			filters={activeFilterLabel}
			disabled={loading || !reportRows.length}
			columns={[
				'Invoice Number',
				'Invoice Date',
				'Vendor',
				'Vendor State',
				'Amount',
				'Packaging',
				'Taxable Amount',
				'IGST',
				'CGST',
				'SGST',
				'Total'
			]}
			rows={reportRows}
			pdfCommand="generate_sales_report_pdf"
			pdfData={salesRegisterPdfData}
			summary={[
				{ label: 'Invoices', value: totalInvoices },
				{ label: 'Taxable Amount', value: formatAmount(totalTaxable) },
				{ label: 'Tax Collected', value: formatAmount(totalTax) },
				{ label: 'Total Sales', value: formatAmount(totalSales) }
			]}
		/>
		<div class="mt-4 grid gap-3 sm:grid-cols-4">
			<div class="rounded-lg border bg-card px-4 py-3">
				<div class="text-xs font-medium uppercase tracking-wide text-muted-foreground">
					Invoices
				</div>
				<div class="mt-1 text-xl font-semibold">{totalInvoices}</div>
			</div>
			<div class="rounded-lg border bg-card px-4 py-3">
				<div class="text-xs font-medium uppercase tracking-wide text-muted-foreground">
					Taxable Amount
				</div>
				<div class="mt-1 text-2xl font-bold tracking-tight">{formatAmount(totalTaxable)}</div>
			</div>
			<div class="rounded-lg border bg-card px-4 py-3">
				<div class="text-xs font-medium uppercase tracking-wide text-muted-foreground">
					Tax Collected
				</div>
				<div class="mt-1 text-3xl font-bold tracking-tight text-amber-500">
					{formatAmount(totalTax)}
				</div>
			</div>
			<div class="rounded-lg border bg-card px-4 py-3">
				<div class="text-xs font-medium uppercase tracking-wide text-muted-foreground">
					Total Sales
				</div>
				<div class="mt-1 text-3xl font-bold tracking-tight text-emerald-500">
					{formatAmount(totalSales)}
				</div>
			</div>
		</div>
	</div>

	<ScrollArea>
		<div class="px-2 py-3">
			{#if loading}
				<p class="p-4 text-sm text-muted-foreground">Loading sales register...</p>
			{:else if rows.length === 0}
				<p class="p-4 text-sm text-muted-foreground">
					No sales invoices found for {selectedYearLabel}.
				</p>
			{:else if filteredRows.length === 0}
				<p class="p-4 text-sm text-muted-foreground">No invoices match the selected filters.</p>
			{:else}
				<Table.Root class="table-auto">
					<Table.Header>
						<Table.Row>
							{#each [['invoice_number', 'Invoice Number'], ['invoice_date', 'Invoice Date'], ['vendor_name', 'Vendor'], ['vendor_state', 'State'], ['amount', 'Amount'], ['taxable_amount', 'Taxable Amount'], ['tax1', 'IGST'], ['tax2', 'CGST'], ['tax3', 'SGST'], ['total_amount', 'Total']] as [key, label]}
								<Table.Head class="cursor-pointer px-2" onclick={() => sortBy(key as SortKey)}>
									{label}
									{sortKey === key ? (sortDirection === 'asc' ? '↑' : '↓') : ''}
								</Table.Head>
							{/each}
						</Table.Row>
					</Table.Header>
					<Table.Body>
						{#each pagedRows as row}
							<Table.Row class="cursor-pointer" onclick={() => openInvoice(row)}>
								<Table.Cell class="p-2 font-medium">{row.invoice_number}</Table.Cell>
								<Table.Cell class="p-2"
									>{row.invoice_date ? formatDate(new Date(row.invoice_date)) : '--'}</Table.Cell
								>
								<Table.Cell class="p-2">{row.vendor_name}</Table.Cell>
								<Table.Cell class="p-2">{row.vendor_state}</Table.Cell>
								<Table.Cell class="p-2 text-right"
									>{formatAmount(Number(row.amount || 0))}</Table.Cell
								>
								<Table.Cell class="p-2 text-right"
									>{formatAmount(Number(row.taxable_amount || 0))}</Table.Cell
								>
								<Table.Cell class="p-2 text-right">{formatAmount(Number(row.tax1 || 0))}</Table.Cell
								>
								<Table.Cell class="p-2 text-right">{formatAmount(Number(row.tax2 || 0))}</Table.Cell
								>
								<Table.Cell class="p-2 text-right">{formatAmount(Number(row.tax3 || 0))}</Table.Cell
								>
								<Table.Cell class="p-2 text-right font-semibold"
									>{formatAmount(Number(row.total_amount || 0))}</Table.Cell
								>
							</Table.Row>
						{/each}
					</Table.Body>
				</Table.Root>
				<div class="flex items-center justify-between px-2 pt-3 text-sm">
					<span class="text-muted-foreground">
						Page {currentPage} of {totalPages} · {filteredRows.length} invoices
					</span>
					<div class="flex gap-2">
						<Button
							variant="outline"
							size="sm"
							onclick={() => (currentPage -= 1)}
							disabled={currentPage <= 1}>Previous</Button
						>
						<Button
							variant="outline"
							size="sm"
							onclick={() => (currentPage += 1)}
							disabled={currentPage >= totalPages}>Next</Button
						>
					</div>
				</div>
				<div class="mt-5 grid gap-4 px-2 pb-4 lg:grid-cols-2">
					<div>
						<h3 class="mb-2 text-sm font-semibold">Vendor Summary</h3>
						{#each vendorTotals.slice(0, 8) as group}
							<div class="flex justify-between border-b py-1 text-sm">
								<span>{group.label} ({group.invoices})</span>
								<span>{formatAmount(group.amount)}</span>
							</div>
						{/each}
					</div>
					<div>
						<h3 class="mb-2 text-sm font-semibold">Monthly Summary</h3>
						{#each monthTotals as group}
							<div class="flex justify-between border-b py-1 text-sm">
								<span>{group.label} ({group.invoices})</span>
								<span>{formatAmount(group.amount)}</span>
							</div>
						{/each}
					</div>
				</div>
			{/if}
		</div>
	</ScrollArea>

	<Sheet.Root bind:open={invoiceDetailDialog}>
		<Sheet.Content side="right" class="sm:max-w-xl">
			<div class="space-y-4">
				<div>
					<h2 class="text-lg font-semibold">Invoice {selectedInvoice?.invoice_number}</h2>
					<p class="text-sm text-muted-foreground">
						{selectedInvoice?.vendor_name} · {selectedInvoice?.vendor_state} · {selectedInvoice?.invoice_date
							? formatDate(new Date(selectedInvoice.invoice_date))
							: '--'}
					</p>
				</div>
				{#if invoiceDetailLoading}
					<p class="text-sm text-muted-foreground">Loading invoice details...</p>
				{:else}
					<Table.Root>
						<Table.Header>
							<Table.Row>
								<Table.Head>Product</Table.Head>
								<Table.Head>Quantity</Table.Head>
								<Table.Head>Rate</Table.Head>
								<Table.Head>Total</Table.Head>
							</Table.Row>
						</Table.Header>
						<Table.Body>
							{#each invoiceDetails as detail}
								<Table.Row>
									<Table.Cell>{detail.short_name}</Table.Cell>
									<Table.Cell>{detail.quantity} {detail.unit || ''}</Table.Cell>
									<Table.Cell>{formatAmount(Number(detail.price_per_unit || 0))}</Table.Cell>
									<Table.Cell
										>{formatAmount(Number(detail.total_amount || detail.amount || 0))}</Table.Cell
									>
								</Table.Row>
							{/each}
						</Table.Body>
					</Table.Root>
				{/if}
			</div>
		</Sheet.Content>
	</Sheet.Root>
</div>
