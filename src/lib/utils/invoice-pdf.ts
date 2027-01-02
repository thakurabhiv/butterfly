import { invoke } from '@tauri-apps/api/core';

export async function generateInvoicePdf(payload: unknown): Promise<Blob> {
	const pdfBuffer = await invoke<ArrayBuffer>('generate_pdf', {
		jsonData: JSON.stringify(payload)
	});

	return new Blob([pdfBuffer], { type: 'application/pdf' });
}

export async function printInvoicePdf(pdf: Blob, name: string): Promise<void> {
	void name;
	const content = Array.from(new Uint8Array(await pdf.arrayBuffer()));
	await invoke('print_pdf', { pdfContent: content });
}
