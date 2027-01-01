<script lang="ts">
    import { cn } from '$lib/utils';
    import { Label } from '$lib/components/ui/label';

    interface KFieldAttributes {
        label?: string,
        validationMsg?: string | undefined | null,
        mandatory?: boolean | undefined | null,
        forId?: string | undefined | null,
        class?: string | undefined | null
    }

    type $$Props = KFieldAttributes;

    export let label: $$Props["label"] = "";
    export let validationMsg: $$Props["validationMsg"] = null;
    export let mandatory: $$Props["mandatory"] = false;
    export let forId: $$Props["forId"] = undefined;
    let className: $$Props["class"] = null;
    export { className as class };

    $: validated = !!validationMsg;
</script>

<div
    class={cn("grid", className, validated ? "k_error" : "")}
>
    <Label
        for={forId}
        class="text-foreground text-center font-bold"
    >
        <span>{@html label}</span>
        {#if mandatory}
            <span class="text-red-600">*</span>
        {/if}
    </Label>
    <div class="mt-2">
        <slot></slot>
    </div>
    <p
        id={forId ? `${forId}-error` : undefined}
        class="mt-1 overflow-hidden text-[0.70rem] text-red-500 {validated ? 'visible' : 'invisible'}"
        role="alert"
        aria-live="polite"
    >
        {validationMsg ? validationMsg : "&nbsp;"}
    </p>
</div>
