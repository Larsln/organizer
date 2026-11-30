<?php

namespace App\Services\Stock;

use App\Enums\RemovalReason;
use App\Models\Box;
use App\Models\Cabinet;
use App\Models\Household;
use App\Models\Item;
use App\Models\ItemLocation;
use App\Models\Removal;
use App\Models\User;
use App\Services\Photos\PhotoStore;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Every change to where things are and how many there are.
 *
 * Each operation is one transaction, so a failed step never leaves an item
 * half moved or a removal without its stock change.
 */
final class StockKeeper
{
    public function __construct(private readonly PhotoStore $photos) {}

    /**
     * Creates an item with its first pieces at a place.
     *
     * @param  array{number: int, title: string, id?: string, description?: ?string, external_barcode?: ?string, hide_when_empty?: ?bool}  $attributes
     */
    public function createItem(Household $household, array $attributes, int $quantity, Place $place): Item
    {
        return DB::transaction(function () use ($household, $attributes, $quantity, $place) {
            $item = $household->items()->create([
                ...(isset($attributes['id']) ? ['id' => $attributes['id']] : []),
                'number' => $attributes['number'],
                'title' => $attributes['title'],
                'description' => $attributes['description'] ?? '',
                'external_barcode' => $attributes['external_barcode'] ?? '',
                'hide_when_empty' => $attributes['hide_when_empty'] ?? $household->hide_empty_items,
            ]);
            $item->locations()->create([...$place->columns(), 'quantity' => $quantity]);

            return $item;
        });
    }

    /**
     * Adds pieces to, or removes pieces from, the place an item was first put in.
     */
    public function changeStock(Item $item, int $delta): void
    {
        DB::transaction(function () use ($item, $delta) {
            $first = $item->locations()->lockForUpdate()->first();
            if ($first === null) {
                $item->locations()->create(['quantity' => max(0, $delta)]);

                return;
            }
            $first->update(['quantity' => max(0, $first->quantity + $delta)]);
        });
    }

    /**
     * Moves pieces of an item from one of its places to another place.
     */
    public function move(Item $item, int $quantity, Place $from, Place $to): void
    {
        DB::transaction(function () use ($item, $quantity, $from, $to) {
            $locations = $item->locations()->lockForUpdate()->get();
            $total = (int) $locations->sum('quantity');

            if ($quantity >= $total) {
                // Everything moves: one single place at the destination.
                $item->locations()->delete();
                $item->locations()->create([...$to->columns(), 'quantity' => $total]);

                return;
            }

            $source = $this->locationAt($locations, $from) ?? $locations->first();
            if ($source !== null) {
                $rest = $source->quantity - $quantity;
                $rest > 0 ? $source->update(['quantity' => $rest]) : $source->delete();
            }
            $target = $this->locationAt($locations, $to);
            if ($target !== null && $target->isNot($source)) {
                $target->update(['quantity' => $target->quantity + $quantity]);
            } else {
                $item->locations()->create([...$to->columns(), 'quantity' => $quantity]);
            }
        });
    }

    /**
     * Takes pieces out of a place: for a while (the stock stays) or for good
     * (the stock at the place goes down).
     *
     * @throws ValidationException when more is taken than is there
     */
    public function takeOut(
        Item $item,
        int $quantity,
        ?ItemLocation $location,
        User $user,
        ?RemovalReason $reason = null,
        string $note = '',
        ?string $id = null,
    ): Removal {
        return DB::transaction(function () use ($item, $quantity, $location, $user, $reason, $note, $id) {
            $location ??= $item->locations()->first();
            $location = $location === null ? null : ItemLocation::query()->lockForUpdate()->find($location->id);
            $place = $location === null ? new Place : Place::of($location);

            $available = ($location?->quantity ?? 0) - $this->outFrom($item, $place);
            if ($quantity > $available) {
                throw ValidationException::withMessages(['quantity' => __('stock.not_enough', ['available' => max(0, $available)])]);
            }

            $removal = $item->removals()->create([
                ...($id === null ? [] : ['id' => $id]),
                ...$place->columns(),
                'user_id' => $user->id,
                'quantity' => $quantity,
                'permanent' => $reason !== null,
                'reason' => $reason,
                'note' => trim($note),
            ]);
            if ($reason !== null) {
                $location?->update(['quantity' => $location->quantity - $quantity]);
            }

            return $removal;
        });
    }

    /**
     * Closes open removals for a number of pieces, oldest first.
     *
     * Without a reason the pieces are back at the place they were taken from,
     * or at `$to`. With a reason they did not come back: they are booked as
     * gone and the stock at their place goes down.
     *
     * @param  list<string>|null  $removalIds  only these removals; all open ones of the item when null
     *
     * @throws ValidationException when more is put back than is out
     */
    public function putBack(
        Item $item,
        int $quantity,
        ?array $removalIds,
        User $user,
        ?Place $to = null,
        ?RemovalReason $writeOff = null,
        string $note = '',
    ): void {
        DB::transaction(function () use ($item, $quantity, $removalIds, $user, $to, $writeOff, $note) {
            // Lock the item's removals first; the sums are read afterwards so
            // two people putting the same pieces back cannot both succeed.
            $item->removals()->where('permanent', false)->lockForUpdate()->get();
            $open = $item->removals()
                ->where('permanent', false)
                ->when($removalIds !== null, fn ($query) => $query->whereIn('id', $removalIds))
                ->withSum('returns as returned', 'quantity')
                ->orderBy('removed_at')
                ->get()
                ->filter(fn (Removal $removal) => $removal->quantity > (int) $removal->returned);

            $out = (int) $open->sum(fn (Removal $removal) => $removal->quantity - (int) $removal->returned);
            if ($quantity > $out) {
                throw ValidationException::withMessages(['quantity' => __('stock.not_out', ['out' => $out])]);
            }

            $remaining = $quantity;
            foreach ($open as $removal) {
                if ($remaining <= 0) {
                    break;
                }
                $amount = min($remaining, $removal->quantity - (int) $removal->returned);
                $source = new Place($removal->box_id === null ? $removal->cabinet_id : null, $removal->box_id);
                $removal->returns()->create([
                    'user_id' => $user->id,
                    'quantity' => $amount,
                    'written_off' => $writeOff !== null,
                ]);

                if ($writeOff !== null) {
                    $item->removals()->create([
                        ...$source->columns(),
                        'user_id' => $user->id,
                        'quantity' => $amount,
                        'permanent' => true,
                        'reason' => $writeOff,
                        'note' => trim($note),
                    ]);
                    $locations = $item->locations()->lockForUpdate()->get();
                    $location = $this->locationAt($locations, $source) ?? $locations->first();
                    $location?->update(['quantity' => max(0, $location->quantity - $amount)]);
                } elseif ($to !== null && ! $to->matches($source->cabinetId, $source->boxId)) {
                    $this->move($item, $amount, $source, $to);
                }
                $remaining -= $amount;
            }
        });
    }

    /**
     * Deletes a box. Its contents are deleted with it, or stay in the
     * household without a place.
     */
    public function deleteBox(Box $box, bool $withContents): void
    {
        DB::transaction(function () use ($box, $withContents) {
            if ($withContents) {
                $boxIds = $box->selfAndDescendantIds();
                $this->deleteItems($box->household_id, ItemLocation::query()->whereIn('box_id', $boxIds)->pluck('item_id'));
                Box::query()->whereIn('id', $boxIds)->delete();

                return;
            }
            // Foreign keys set the place of the contents to null.
            $box->delete();
        });
    }

    /**
     * Deletes a cabinet. Its contents are deleted with it, or stay in the
     * household without a place.
     */
    public function deleteCabinet(Cabinet $cabinet, bool $withContents): void
    {
        DB::transaction(function () use ($cabinet, $withContents) {
            if ($withContents) {
                foreach ($cabinet->boxes as $box) {
                    $this->deleteBox($box, true);
                }
                $this->deleteItems($cabinet->household_id, ItemLocation::query()->where('cabinet_id', $cabinet->id)->pluck('item_id'));
            }
            $cabinet->delete();
        });
    }

    /**
     * @param  Collection<int, string>  $itemIds
     */
    private function deleteItems(string $householdId, Collection $itemIds): void
    {
        Item::query()->whereIn('id', $itemIds)->delete();
        $this->photos->forgetItems($householdId, $itemIds->unique());
    }

    /**
     * @param  iterable<ItemLocation>  $locations
     */
    private function locationAt(iterable $locations, Place $place): ?ItemLocation
    {
        foreach ($locations as $location) {
            if ($place->matches($location->cabinet_id, $location->box_id)) {
                return $location;
            }
        }

        return null;
    }

    private function outFrom(Item $item, Place $place): int
    {
        return (int) $item->removals()
            ->where('permanent', false)
            ->withSum('returns as returned', 'quantity')
            ->get()
            ->filter(fn (Removal $removal) => $place->matches($removal->cabinet_id, $removal->box_id))
            ->sum(fn (Removal $removal) => max(0, $removal->quantity - (int) $removal->returned));
    }
}
