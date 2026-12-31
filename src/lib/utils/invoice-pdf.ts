import { invoke } from '@tauri-apps/api/core';

export async function generateInvoicePdf(payload: unknown): Promise<Blob> {
	const pdfBuffer = await invoke<ArrayBuffer>('generate_pdf', {
		jsonData: JSON.stringify(payload)
	});

	return new Blob([pdfBuffer], { type: 'application/pdf' });
}
