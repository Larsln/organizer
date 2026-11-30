<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\HouseholdResource;
use App\Models\Household;
use App\Models\User;
use App\Services\Photos\PhotoStore;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;

class HouseholdController extends Controller
{
    /**
     * List the households of the signed-in person.
     */
    public function index(Request $request): AnonymousResourceCollection
    {
        return HouseholdResource::collection($request->user()->households()->orderBy('name')->get());
    }

    /**
     * Create a household. The person who creates it owns it, and it starts
     * with a set of common categories.
     */
    public function store(Request $request): HouseholdResource
    {
        $data = $request->validate(['name' => ['required', 'string', 'max:100']]);

        $household = DB::transaction(function () use ($request, $data) {
            $household = Household::create($data);
            $household->users()->attach($request->user(), ['role' => 'owner']);
            $household->categories()->createMany(
                array_map(fn (string $name) => ['name' => $name], __('households.default_categories')),
            );

            return $household;
        });

        return new HouseholdResource($household);
    }

    /**
     * Rename a household or change what new items do once they are used up.
     */
    public function update(Request $request, Household $household): HouseholdResource
    {
        $this->requireManager($request, $household);
        $household->update($request->validate([
            'name' => ['sometimes', 'required', 'string', 'max:100'],
            'hide_empty_items' => ['sometimes', 'boolean'],
        ]));

        return new HouseholdResource($household);
    }

    /**
     * Delete a household with everything in it.
     */
    public function destroy(Request $request, Household $household, PhotoStore $photos): Response
    {
        abort_unless($household->roleOf($request->user()) === 'owner', 403);
        $household->delete();
        $photos->forgetHousehold($household->id);

        return response()->noContent();
    }

    /**
     * Leave a household. When the owner leaves, the member who has been
     * there longest takes over; an empty household is deleted.
     */
    public function leave(Request $request, Household $household, PhotoStore $photos): Response
    {
        DB::transaction(function () use ($request, $household, $photos) {
            $role = $household->roleOf($request->user());
            $household->users()->detach($request->user());

            $next = $household->users()->orderByPivot('joined_at')->orderBy('users.id')->first();
            if ($next === null) {
                $household->delete();
                $photos->forgetHousehold($household->id);
            } elseif ($role === 'owner') {
                $household->users()->updateExistingPivot($next->id, ['role' => 'owner']);
            }
        });

        return response()->noContent();
    }

    /**
     * List the members of a household.
     */
    public function members(Household $household): JsonResponse
    {
        $members = $household->users()->orderByPivot('joined_at')->get()->map(fn (User $user) => [
            'user_id' => $user->id,
            'household_id' => $household->id,
            'role' => $user->pivot->role,
            'name' => $user->name,
            'email' => $user->email,
        ]);

        return response()->json(['data' => $members]);
    }

    /**
     * Remove a member from a household.
     */
    public function removeMember(Request $request, Household $household, User $user): Response
    {
        $this->requireManager($request, $household);
        abort_if($household->roleOf($user) === 'owner', 403);
        $household->users()->detach($user);

        return response()->noContent();
    }
}
