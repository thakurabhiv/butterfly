<script lang="ts">
	import { onMount } from 'svelte';
	import { isTauri } from '@tauri-apps/api/core';
	import { check } from '@tauri-apps/plugin-updater';
	import { relaunch } from '@tauri-apps/plugin-process';
	import { toast } from 'svelte-sonner';
	import { TOAST_UPDATES, ToastMessageType, type ToastMessage } from "$lib/utils/stores";
	import * as AlertDialog from '$lib/components/ui/alert-dialog';

	let availableUpdate = $state<Awaited<ReturnType<typeof check>>>(null);
	let dialogOpen = $state(false);
	let installing = $state(false);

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
		try {
			await availableUpdate.downloadAndInstall();
			await relaunch();
		} catch (error) {
			console.error('Failed to install update', error);
			let message: ToastMessage = {
				type: ToastMessageType.ERROR,
				title: 'Update installation failed',
				description: String(error),
			};
			TOAST_UPDATES.set(message);
		} finally {
			installing = false;
		}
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
			<AlertDialog.Footer>
				<AlertDialog.Cancel disabled={installing}>Later</AlertDialog.Cancel>
				<AlertDialog.Action onclick={() => void installUpdate()} disabled={installing}>
					{installing ? 'Installing...' : 'Install and restart'}
				</AlertDialog.Action>
			</AlertDialog.Footer>
		</AlertDialog.Content>
	</AlertDialog.Root>
{/if}
