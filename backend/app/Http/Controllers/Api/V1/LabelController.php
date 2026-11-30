<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\LabelResource;
use App\Models\Category;
use App\Models\Household;
use App\Models\Tag;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Validation\ValidationException;

/**
 * Categories and tags: the two lists of names a household sorts things by.
 */
class LabelController extends Controller
{
    public function categories(Household $household): AnonymousResourceCollection
    {
        return LabelResource::collection($household->categories()->orderBy('name')->get());
    }

    public function storeCategory(Request $request, Household $household): LabelResource
    {
        return $this->store($request, $household->categories(), 'categories');
    }

    /**
     * Delete a category. Things that carried it simply lose it.
     */
    public function destroyCategory(Category $category): Response
    {
        $category->delete();

        return response()->noContent();
    }

    public function tags(Household $household): AnonymousResourceCollection
    {
        return LabelResource::collection($household->tags()->orderBy('name')->get());
    }

    public function storeTag(Request $request, Household $household): LabelResource
    {
        return $this->store($request, $household->tags(), 'tags');
    }

    public function destroyTag(Tag $tag): Response
    {
        $tag->delete();

        return response()->noContent();
    }

    /**
     * @param  HasMany<Category, Household>|HasMany<Tag, Household>  $labels
     *
     * @throws ValidationException
     */
    private function store(Request $request, HasMany $labels, string $table): LabelResource
    {
        $name = trim($request->validate(['name' => ['required', 'string', 'max:100']])['name']);
        $chosen = $this->chosen($request, $table);

        if ((clone $labels)->whereRaw('lower(name) = ?', [mb_strtolower($name)])->exists()) {
            throw ValidationException::withMessages(['name' => __('households.name_taken')]);
        }

        return new LabelResource($labels->create([...$chosen, 'name' => $name]));
    }
}
