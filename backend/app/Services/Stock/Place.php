<?php

namespace App\Services\Stock;

use App\Models\ItemLocation;

/**
 * Where something is put: a cabinet, a box, or no fixed place.
 */
final readonly class Place
{
    public function __construct(
        public ?string $cabinetId = null,
        public ?string $boxId = null,
    ) {}

    /**
     * Reads a place from request data such as `['cabinet_id' => …]`.
     * A box wins over a cabinet: a thing in a box is not also directly in a cabinet.
     *
     * @param  array<string, mixed>|null  $data
     */
    public static function from(?array $data): self
    {
        $boxId = $data['box_id'] ?? null;

        return new self($boxId === null ? ($data['cabinet_id'] ?? null) : null, $boxId);
    }

    public static function of(ItemLocation $location): self
    {
        return new self($location->box_id === null ? $location->cabinet_id : null, $location->box_id);
    }

    public function matches(?string $cabinetId, ?string $boxId): bool
    {
        return $this->boxId === $boxId && $this->cabinetId === ($boxId === null ? $cabinetId : null);
    }

    /**
     * @return array{cabinet_id: ?string, box_id: ?string}
     */
    public function columns(): array
    {
        return ['cabinet_id' => $this->cabinetId, 'box_id' => $this->boxId];
    }
}
