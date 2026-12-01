<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\ItemPhotoResource;
use App\Models\Item;
use App\Models\ItemPhoto;
use App\Services\Photos\PhotoStore;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Symfony\Component\HttpFoundation\StreamedResponse;

class PhotoController extends Controller
{
    public function index(Item $item): AnonymousResourceCollection
    {
        return ItemPhotoResource::collection($item->photos);
    }

    /**
     * Add a photo to an item.
     */
    public function store(Request $request, Item $item, PhotoStore $photos): ItemPhotoResource
    {
        $request->validate(['photo' => ['required', 'image', 'mimes:jpeg,png,heic,webp', 'max:15360']]);
        $chosen = $this->chosen($request, 'item_photos');

        return new ItemPhotoResource(
            $item->photos()->create([
                ...$chosen,
                'path' => $photos->put($item, $request->file('photo')),
                'position' => ((int) $item->photos()->max('position')) + ($item->photos()->exists() ? 1 : 0),
            ]),
        );
    }

    /**
     * Arrange the photos of an item: the named ones in the given order, then
     * any the request did not name, as they were.
     */
    public function reorder(Request $request, Item $item): Response
    {
        $ids = $request->validate(['ids' => ['required', 'array'], 'ids.*' => ['uuid']])['ids'];

        DB::transaction(function () use ($item, $ids) {
            $photos = $item->photos()->lockForUpdate()->get();
            $named = collect($ids)->unique()->map(fn (string $id) => $photos->firstWhere('id', $id))->filter();
            $named->concat($photos->reject(fn (ItemPhoto $photo) => $named->contains('id', $photo->id)))
                ->values()
                ->each(fn (ItemPhoto $photo, int $position) => $photo->update(['position' => $position]));
        });

        return response()->noContent();
    }

    public function destroy(ItemPhoto $photo, PhotoStore $photos): Response
    {
        $photos->delete($photo->path);
        $photo->delete();

        return response()->noContent();
    }

    /**
     * The image itself. Reached through the signed link of the photo, so it
     * needs no token.
     */
    public function file(ItemPhoto $photo): StreamedResponse
    {
        abort_unless(Storage::exists($photo->path), 404);

        return Storage::response($photo->path, headers: ['Cache-Control' => 'private, max-age=21600']);
    }
}
