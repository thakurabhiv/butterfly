export type GstSplit = {
	igst: number;
	cgst: number;
	sgst: number;
};

const paise = (value: number) => Math.round((Number.isFinite(value) ? value : 0) * 100);
const rupees = (value: number) => value / 100;

export function calculateGstSplit(taxable: number, rate: number, interstate: boolean): GstSplit {
	const taxPaise = Math.round(paise(taxable) * rate / 100);
	if (interstate) return { igst: rupees(taxPaise), cgst: 0, sgst: 0 };

	const cgstPaise = Math.floor(taxPaise / 2);
	return {
		igst: 0,
		cgst: rupees(cgstPaise),
		sgst: rupees(taxPaise - cgstPaise)
	};
}

export function calculateInvoiceTotals(
	lines: Array<{ amount: number; taxRate: number }>,
	packagingCharges = 0,
	interstate = false
) {
	const packagingPaise = paise(packagingCharges);
	const taxable = lines.reduce((sum, line) => sum + paise(line.amount), 0) + packagingPaise;
	const tax = lines.reduce(
		(sum, line) => {
			const split = calculateGstSplit(line.amount, line.taxRate, interstate);
			return {
				igst: sum.igst + paise(split.igst),
				cgst: sum.cgst + paise(split.cgst),
				sgst: sum.sgst + paise(split.sgst)
			};
		},
		{ igst: 0, cgst: 0, sgst: 0 }
	);
	if (packagingPaise) {
		const packagingRate = lines[0]?.taxRate ?? 0;
		const split = calculateGstSplit(packagingCharges, packagingRate, interstate);
		tax.igst += paise(split.igst);
		tax.cgst += paise(split.cgst);
		tax.sgst += paise(split.sgst);
	}
	const totalTax = tax.igst + tax.cgst + tax.sgst;
	const grandTotal = taxable + totalTax;
	const roundedTotal = Math.round(grandTotal / 100) * 100;

	return {
		taxable: rupees(taxable),
		igst: rupees(tax.igst),
		cgst: rupees(tax.cgst),
		sgst: rupees(tax.sgst),
		roundOff: rupees(roundedTotal - grandTotal),
		grandTotal: rupees(roundedTotal)
	};
}
