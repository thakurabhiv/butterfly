<script lang="ts" module>
	import * as PDFJS from 'pdfjs-dist';

	// set worker js path
	PDFJS.GlobalWorkerOptions.workerSrc = new URL('pdfjs-dist/build/pdf.worker.mjs', import.meta.url).toString();

	export type KPDFViewerAttributes = {
		name: string,
		src: Blob,
		scaleIncrement?: number,
		onPrintEnd?: Function,
		onSave?: Function,
		onSaveError?: Function
	};
</script>
<script lang="ts">
	import { tick, onMount } from 'svelte';

    import { Separator } from '$lib/components/ui/separator';
    import { Input } from '$lib/components/ui/input';
	import { ScrollArea } from '$lib/components/ui/scroll-area';

	import { ZoomIn, ZoomOut, Printer, Save, Loader2 } from 'lucide-svelte';

    import type {
        PDFDocumentProxy, PageViewport
    } from 'pdfjs-dist/types/src/pdf';
    import type { RenderParameters } from 'pdfjs-dist/types/src/display/api';
	import PrintJS from 'print-js';

	import { time, blobToBase64, blobToUint8Array, log } from '$lib/utils/common';
	import { invoke } from "@tauri-apps/api/core";

	let {
		name,
		src,
		scaleIncrement = 0.2,
		onPrintEnd = () => {},
		onSave = () => {},
		onSaveError = () => {},
	}: KPDFViewerAttributes = $props();

	let pages: string[] = $state([]);
	let canvasArray = $state([] as HTMLCanvasElement[]);
	let scale = $state(1.5);
	let scalePercent = $derived((scale*100).toFixed(0) + "%");
	let pdfDocument: PDFDocumentProxy;
	let isLoading = $state(false);

	const startIfReady = async () => {
		if (src && src.size > 0) {
			await time(500);
			start(src);
		}
	}

	const start = (pdfBlob: Blob) => {
		// isLoading = true;
		pages = [];

		pdfBlob.arrayBuffer()
			.then((buffer: ArrayBuffer) => {
				loadPDF(buffer)
			})
			.catch((reason) => {
				// isLoading = false;
				console.log(reason);
			})
	}

	const loadPDF = (buffer: ArrayBuffer) => {
		let loadingTask = PDFJS.getDocument(buffer);
		loadingTask.promise.then((document: PDFDocumentProxy) => {
			pdfDocument = document;
			const noOfPages = pdfDocument.numPages;

			pages = [];
			for (let i = 1; i <= noOfPages; i++) {
				pages.push(`page_#${i}`);
			}

			tick().then(() => {
				startRendering()
			});
		}).catch((reason) => {
			// isLoading = false;
			console.log(reason);
		});
	}

	const startRendering = async () => {
		// isLoading = true;
		try {
			const renderTasks = [];

			for (let i = 1; i <= canvasArray.length; i++) {
				let canvas = canvasArray[i-1];
				let page = await pdfDocument.getPage(i);

				let viewport = page.getViewport({ scale }) as PageViewport;
				let canvasContext = canvas.getContext("2d");

				canvas.height = viewport.height;
				canvas.width = viewport.width;

				let renderContext = { canvasContext, viewport } as RenderParameters;
				renderTasks.push(page.render(renderContext).promise);
			}

			await Promise.all(renderTasks);
		} catch (reason) {
			console.log(reason);
		} finally {
			// isLoading = false;
		}
	}

	const changeScale = (increase: boolean) => {
        if (increase) {
            scale += scaleIncrement;
			startRendering();
        } else if (scale != 1) {
            scale -= scaleIncrement;
			startRendering();
        }

    }

	const printPDF = async () => {
        let base64PDF = await blobToBase64(src as unknown as Blob);
        const indexOfComma = base64PDF.indexOf(",");
        if (indexOfComma != -1) {
            base64PDF = base64PDF.substring(indexOfComma + 1);
        }
        
        PrintJS({
			printable: base64PDF,
			type: "pdf",
			base64: true,
			onLoadingEnd: onPrinterLoadingEnd,
			showModal: true,
			modalMessage: `Loading document ${name}`,
			documentTitle: name
		});
    }

	const saveFile = () => {
		invoke("open_dialog_for_file_save", {
			fileName: name,
			title: `Save ${name}`,
			filterName: "Pdf",
			extensions: ["pdf"]
		})
		.then(async (filePath: any) => {
			log(`File path: ${filePath}`);

			const content = await blobToUint8Array(src);
			invoke("write_file_content", { filePath, fileContent: content })
				.then(() => {
					log(`File saved successfully at path: ${filePath}`);
					onSave({ name, filePath });
				})
				.catch((err) => {
					log(`Error while saving file: ${err}`, "error");
					onSaveError(err);
				});
		})
		.catch((err) => {
			log(`Error while saving file: ${err}`);
		})
	};

	const onPrinterLoadingEnd = () => {
		log("Printer loading ends\n");
		onPrintEnd();
	}

	onMount(startIfReady);
</script>

<div class="h-full w-full">
	<div class="h-full w-full grid grid-flow-row">
		<div class="flex flex-row w-full h-10 p-1 border-b-[1px]">
			<div class="flex justify-start items-center text-sm">{name}</div>
			<div id="controls" class="flex justify-end items-center w-full pr-9">
				<div class="flex flex-row gap-3 items-center">
                    <Separator orientation="vertical" class="h-7"/>
					<button tabindex={-1} onclick={() => changeScale(true)}>
						<ZoomIn class="h-5 w-5 cursor-pointer hover:text-primary" />
					</button>
                    <div>
						<Input class="w-14 h-7 px-1 text-center" readonly tabindex={-1} value={scalePercent}/>
					</div>
					<button tabindex={-1} onclick={() => changeScale(false)}>
						<ZoomOut class="h-5 w-5 cursor-pointer hover:text-primary" />
					</button>
                    <Separator orientation="vertical" class="h-7"/>
					<button tabindex={-1} onclick={printPDF}>
						<Printer class="h-5 w-5 cursor-pointer hover:text-primary"/>
					</button>
					<button tabindex={-1} onclick={saveFile}>
						<Save class="h-5 w-5 cursor-pointer hover:text-primary"/>
					</button>
				</div>
			</div>
		</div>
		<ScrollArea orientation="both" class="relative h-[94vh]">
			{#if isLoading}
				<div class="absolute inset-0 z-10 flex items-center justify-center bg-background/70">
					<Loader2 class="h-10 w-10 animate-spin text-primary" />
				</div>
			{/if}
			{#each pages as page, idx}
				<div class="mt-2 relative flex justify-center" data-page={page}>
					<canvas bind:this={canvasArray[idx]}></canvas>
				</div>
			{/each}
		</ScrollArea>
	</div>
</div>
