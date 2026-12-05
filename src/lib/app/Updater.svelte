<script lang="ts">
	import { onMount } from 'svelte';
	import { isTauri } from '@tauri-apps/api/core';
	import { check } from '@tauri-apps/plugin-updater';
	import { relaunch } from '@tauri-apps/plugin-process';
	import { toast } from 'svelte-sonner';
	import { TOAST_UPDATES, ToastMessageType, type ToastMessage } from '$lib/utils/stores';
	import * as AlertDialog from '$lib/components/ui/alert-dialog';
	import * as Progress from '$lib/components/ui/progress';

	let availableUpdate = $state<Awaited<ReturnType<typeof check>>>(null);
	let dialogOpen = $state(false);
	let installing = $state(false);

	let downloaded = $state(0);
	let contentLength = $state<number | undefined>();
	let downloadFinished = $state(false);
	let progressPercent = $derived(
		contentLength ? Math.min(100, (downloaded / contentLength) * 100) : 0
	);

	onMount(() => {
		if (isTauri()) {
			void checkForUpdates();
		}
	});

	const checkForUpdates = async () => {
		try {
			availableUpdate = await check();
			if (availableUpdate) {
				dialogOpen = true;
			}
		} catch (error) {
			console.error('Failed to check for updates', error);
		}
	};

	const installUpdate = async () => {
		if (!availableUpdate || installing) return;

		installing = true;
		downloaded = 0;
		contentLength = undefined;
		downloadFinished = false;
		try {
			await availableUpdate.downloadAndInstall((event) => {
				switch (event.event) {
					case 'Started':
						contentLength = event.data.contentLength;
						break;
					case 'Progress':
						downloaded += event.data.chunkLength;
						break;
					case 'Finished':
						downloadFinished = true;
						break;
				}
			});
			await relaunch();
		} catch (error) {
			console.error('Failed to install update', error);
			let message: ToastMessage = {
				type: ToastMessageType.ERROR,
				title: 'Update installation failed',
				description: String(error)
			};
			TOAST_UPDATES.set(message);
		} finally {
			installing = false;
		}
	};

	const formatBytes = (bytes: number) => {
		if (bytes < 1024) return `${bytes} B`;
		const units = ['KB', 'MB', 'GB'];
		let size = bytes / 1024;
		let unit = 0;
		while (size >= 1024 && unit < units.length - 1) {
			size /= 1024;
			unit += 1;
		}
		return `${size.toFixed(1)} ${units[unit]}`;
	};
</script>

{#if availableUpdate}
	<AlertDialog.Root bind:open={dialogOpen}>
		<AlertDialog.Content>
			<AlertDialog.Header>
				<AlertDialog.Title>Update available</AlertDialog.Title>
				<AlertDialog.Description>
					Version {availableUpdate.version} is ready to install. The app will restart when installation
					is complete.
				</AlertDialog.Description>
			</AlertDialog.Header>
			{#if installing}
				<div class="space-y-2" aria-live="polite">
					<div class="flex justify-between gap-4 text-sm">
						<span>{downloadFinished ? 'Installing update...' : 'Downloading update...'}</span>
						{#if downloadFinished}
							<span>100%</span>
						{:else if contentLength}
							<span>{Math.round(progressPercent)}%</span>
						{/if}
					</div>
					<Progress.Root
						value={downloadFinished ? 100 : progressPercent}
						aria-label="Update download progress"
					/>
					<p class="text-xs text-muted-foreground">
						{#if contentLength}
							{formatBytes(downloaded)} of {formatBytes(contentLength)}
						{:else}
							{formatBytes(downloaded)} downloaded
						{/if}
					</p>
				</div>
			{/if}
			<AlertDialog.Footer>
				<AlertDialog.Cancel disabled={installing}>Later</AlertDialog.Cancel>
				<AlertDialog.Action onclick={() => void installUpdate()} disabled={installing}>
					{installing
						? downloadFinished
							? 'Installing...'
							: 'Downloading...'
						: 'Install and restart'}
				</AlertDialog.Action>
			</AlertDialog.Footer>
		</AlertDialog.Content>
	</AlertDialog.Root>
{/if}
