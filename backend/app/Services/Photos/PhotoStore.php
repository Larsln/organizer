<?php

namespace App\Services\Photos;

use App\Models\Item;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Where the photos of items lie on the private disk:
 * `photos/<household>/<item>/<file>`.
 *
 * Rows of photos go with their item through the database. The files do not,
 * so everything that deletes items or households tells this store.
 */
final class PhotoStore
{
    /**
     * Stores an uploaded photo of an item and returns its path.
     */
    public function put(Item $item, UploadedFile $file): string
    {
        return $file->storeAs(
            "photos/{$item->household_id}/{$item->id}",
            Str::uuid().'.'.($file->guessExtension() ?? 'jpg'),
        );
    }

    public function delete(string $path): void
    {
        Storage::delete($path);
    }

    /**
     * Removes the photos of items that are being deleted.
     *
     * @param  iterable<string>  $itemIds
     */
    public function forgetItems(string $householdId, iterable $itemIds): void
    {
        foreach ($itemIds as $itemId) {
            Storage::deleteDirectory("photos/{$householdId}/{$itemId}");
        }
    }

    public function forgetHousehold(string $householdId): void
    {
        Storage::deleteDirectory("photos/{$householdId}");
    }
}
