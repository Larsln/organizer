<?php

namespace App\Services\Stock;

use App\Models\BoxRemoval;
use App\Models\Household;
use App\Models\Removal;
use Illuminate\Support\Collection;

/**
 * What is out of its place in a household right now.
 *
 * Read once per request and asked for every item and box that the response
 * lists, instead of one query per row.
 */
final class OutLedger
{
    /**
     * @param  Collection<int, Removal>  $removals  open removals, each with `out` set
     * @param  Collection<string, BoxRemoval>  $boxes  open box removals by box id
     */
    private function __construct(
        public readonly Collection $removals,
        public readonly Collection $boxes,
    ) {}

    public static function for(Household $household): self
    {
        $removals = Removal::query()
            ->whereHas('item', fn ($query) => $query->where('household_id', $household->id))
            ->where('permanent', false)
            ->withSum('returns as returned', 'quantity')
            ->with(['item:id,title,household_id', 'item.locations', 'cabinet:id,title', 'box:id,title'])
            ->orderBy('removed_at')
            ->get()
            ->each(fn (Removal $removal) => $removal->setAttribute('out', $removal->quantity - (int) $removal->returned))
            ->filter(fn (Removal $removal) => $removal->out > 0)
            ->values();

        $boxes = BoxRemoval::query()
            ->whereHas('box', fn ($query) => $query->where('household_id', $household->id))
            ->whereNull('returned_at')
            ->with('box:id,title')
            ->get()
            ->keyBy('box_id');

        return new self($removals, $boxes);
    }

    /**
     * Pieces of an item that are out. With a place, only those taken from it.
     */
    public function out(string $itemId, ?Place $from = null): int
    {
        return (int) $this->open($itemId, $from)->sum('out');
    }

    /**
     * The open removals of an item, oldest first. With a place, only those taken from it.
     *
     * @return Collection<int, Removal>
     */
    public function open(string $itemId, ?Place $from = null): Collection
    {
        return $this->removals
            ->where('item_id', $itemId)
            ->filter(fn (Removal $removal) => $from === null || $from->matches($removal->cabinet_id, $removal->box_id))
            ->values();
    }

    public function boxIsOut(string $boxId): bool
    {
        return $this->boxes->has($boxId);
    }
}
