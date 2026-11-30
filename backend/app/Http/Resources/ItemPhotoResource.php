<?php

namespace App\Http\Resources;

use App\Models\ItemPhoto;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;
use Illuminate\Support\Facades\URL;

/**
 * @mixin ItemPhoto
 */
class ItemPhotoResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'item_id' => $this->item_id,
            // Photos are private; the link works for a few hours without a token,
            // so image views can load it directly.
            'url' => URL::temporarySignedRoute('photos.file', now()->addHours(6), ['photo' => $this->id]),
        ];
    }
}
