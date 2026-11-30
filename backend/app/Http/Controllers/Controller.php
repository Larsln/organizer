<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\Household;
use App\Services\Stock\Place;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

abstract class Controller
{
    /**
     * Reads a place from the request: a cabinet or a box of the household,
     * or neither for "no fixed place".
     */
    protected function place(Request $request, Household $household, string $prefix = ''): Place
    {
        $key = $prefix === '' ? null : rtrim($prefix, '.');
        $data = $request->validate([
            ...($key === null ? [] : [$key => ['nullable', 'array']]),
            "{$prefix}cabinet_id" => ['nullable', 'uuid', Rule::exists('cabinets', 'id')->where('household_id', $household->id)],
            "{$prefix}box_id" => ['nullable', 'uuid', Rule::exists('boxes', 'id')->where('household_id', $household->id)],
        ]);

        return Place::from($key === null ? $data : ($data[$key] ?? null));
    }

    /**
     * What a device may choose itself for a new thing, so it can create it
     * without a connection and send it later: the id, and for things with a
     * label a number its person reserved.
     *
     * @return array{id?: string, number?: int}
     */
    protected function chosen(Request $request, string $table, bool $numbered = false): array
    {
        return $request->validate([
            'id' => ['sometimes', 'uuid', Rule::unique($table, 'id')],
            ...($numbered ? ['number' => ['sometimes', 'integer', 'min:1']] : []),
        ]);
    }

    /**
     * Only people who manage the household may do this.
     */
    protected function requireManager(Request $request, Household $household): void
    {
        abort_unless(in_array($household->roleOf($request->user()), ['owner', 'admin'], true), 403);
    }

    /**
     * Sets the categories of a cabinet, box or item to the named ones of its household.
     *
     * @param  list<string>|null  $names  null leaves the categories as they are
     */
    protected function syncCategories(object $model, ?array $names): void
    {
        if ($names === null) {
            return;
        }
        $ids = Category::query()
            ->where('household_id', $model->household_id)
            ->whereIn('name', $names)
            ->pluck('id');
        $model->categories()->sync($ids);
    }
}
