<script lang="ts">
	import type { WithElementRef } from "bits-ui";
	import type { HTMLInputAttributes } from "svelte/elements";
    import { Input } from '$lib/components/ui/input';
	import { Loader } from 'lucide-svelte';
	import { debounceWrapper } from '$lib/utils/common';

	const DEFAULT_THRESHOLD = 1;
	const DEFAULT_DEBOUNCE = 500;

	interface Data {
		src: any[] | Function,
		key?: string
	}

	export type KAutoCompleteAttributes = WithElementRef<HTMLInputAttributes> & {
		onSelection?: Function,
		onEmpty?: Function,
		onCreate?: Function,
		createLabel?: string,
		data: Data,
		threshold?: number,
		debounce?: number,
		mode?: "loose" | "strict"
	};

	let {
		value = $bindable(),
		data,
		onSelection = () => {},
		onEmpty = () => {},
		onCreate = undefined,
		createLabel = 'Create new',
		threshold = DEFAULT_THRESHOLD,
		debounce = DEFAULT_DEBOUNCE,
		mode = "strict",
		...rest
	}: KAutoCompleteAttributes = $props(); 

	let filteredData: string[] | any[] = $state([]);
	let displayData = $derived.by(() => {
		return !data.key ? [...filteredData] : filteredData.map((value: any) => value[data.key as string]);
	});

	let show = $state(false);
	let cursor = $state(-1);
	let isDataLoading = $state(false);
	let requestId = 0;

	let inputElement: any
	export function focus() {
		inputElement.focus()
	}

	const filter = (data: any[], key: string | undefined, query: string): any[] => {
		query = query.toLowerCase();
		return data.filter((value: any) => {
			if (typeof value == 'string' || !key) {
				return value.toLowerCase().indexOf(query) != -1;
			}

			return value[key as string].toLowerCase().indexOf(query) != -1;
		});
	}

	const onInput = async (event: any) => {
		const text = (event.target.value as string || '').trim();
		const currentRequest = ++requestId;
		if (text.length < (threshold || DEFAULT_THRESHOLD) || text.length == 0) {
			filteredData = []
			show = false;
			cursor = -1;
			onEmpty();
			return;
		}

		if (data == undefined || data == null) {
			return;
		}
		
		isDataLoading = true;
		if (Array.isArray(data.src)) {
			filteredData = filter(data.src, data.key, text);
			isDataLoading = false;
			show = filteredData.length > 0 || Boolean(onCreate);
		} else if (data.src instanceof Function) {
			if (data.src.constructor.name == 'AsyncFunction') {
				(data.src(text) as Promise<any[]>)
				.then((value) => {
					if (currentRequest !== requestId) return;
					filteredData = value
					isDataLoading = false;
					cursor = -1;
					show = filteredData.length > 0 || Boolean(onCreate);
				})
				.catch((err) => {
					if (currentRequest !== requestId) return;
					console.error(err);
					isDataLoading = false;
					filteredData = [];
					cursor = -1;
					show = false;
				});
			} else {
				filteredData = data.src(text);
				isDataLoading = false;
				show = filteredData.length > 0;
			}
		}
	}
	const debouncedOnInput = debounceWrapper(onInput, debounce || DEFAULT_DEBOUNCE);

	const checkEmpty = (event: any) => {
		const text = (event.target.value as string || '').trim();
		if (text.length == 0) onEmpty();
	}

	const selectItem = (index: number) => {
		console.log('Selecting item at index:', index);
		if (index < 0 || index >= filteredData.length) return;

		value = displayData[index];
		onSelection({ data: { ...filteredData[index] } });
		cursor = -1;
		show = false;
	}

	const onKeyPress = (event: any) => {
		if (isDataLoading) {
			return;
		}

		const key = event.key;
		console.log('Key pressed:', key);
		const hasCreateOption = Boolean(onCreate && !filteredData.length);
		const optionCount = filteredData.length + (hasCreateOption ? 1 : 0);
		switch (key) {
			case "ArrowDown":
				if (!optionCount) return;
				event.preventDefault();
				cursor = (cursor + 1) % optionCount;
				break;
			case "ArrowUp":
				if (!optionCount) return;
				event.preventDefault();
				cursor = cursor <= 0 ? optionCount - 1 : cursor - 1;
				break;
			case "Enter":
				if (cursor >= 0) {
					event.preventDefault();
					if (cursor < filteredData.length) {
						selectItem(cursor);
					} else if (hasCreateOption) {
						onCreate?.();
						show = false;
						cursor = -1;
					}
				}
				break;
			case "Escape":
				show = false;
				cursor = -1;
				break;
		}
	}

	const onBlur = () => {
		show = false;
		cursor = -1;
	}
</script>

<div class="relative">
	<Input
		bind:this={inputElement}
		bind:value
		onblur={onBlur}
		onkeyup={onKeyPress}
		oninput={(evt) => {
			debouncedOnInput(evt);
			checkEmpty(evt);
		}}
		role="combobox"
		aria-autocomplete="list"
		aria-expanded={show}
		aria-busy={isDataLoading}
		aria-activedescendant={cursor >= 0 ? `${rest.id ?? 'autocomplete'}-option-${cursor}` : undefined}
		{...rest}
	/>
	{#if isDataLoading}
		<div class="absolute top-1 right-1">
			<Loader class="animate-[spin_2000ms_linear_infinite] text-gray-600"/>
		</div>
	{/if}
	{#if show}
		<div
			class="absolute left-0 z-50 mt-1 max-h-60 w-full overflow-auto border bg-background p-1 shadow-md"
			role="listbox"
		>
				{#each displayData as _data, idx}
					<div
						id={`${rest.id ?? 'autocomplete'}-option-${idx}`}
						class="cursor-pointer px-2 py-1 text-sm {idx == cursor ? "bg-accent text-accent-foreground" : ""}"
						role="option"
						tabindex="-1"
						aria-selected={idx == cursor}
						onmousedown={(event) => {
							event.preventDefault();
							selectItem(idx);
						}}
						title={String(_data)}
					>
						{_data}
					</div>
				{/each}
				{#if !filteredData.length && onCreate}
					<button
						type="button"
						class="w-full px-2 py-1 text-left text-sm text-primary hover:bg-accent {cursor === 0 ? 'bg-accent text-accent-foreground' : ''}"
						onkeydown={(event) => {
							if (event.key === 'Enter' || event.key === ' ') {
								event.preventDefault();
								onCreate?.();
							}
						}}
						onmousedown={(event) => {
							event.preventDefault();
							onCreate();
						}}
					>
						+ {createLabel}
					</button>
				{/if}
		</div>
	{/if}
</div>