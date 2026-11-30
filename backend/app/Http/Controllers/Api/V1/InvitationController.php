<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\InvitationResource;
use App\Models\Household;
use App\Models\Invitation;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class InvitationController extends Controller
{
    /**
     * List the open invitations into a household.
     */
    public function index(Household $household): AnonymousResourceCollection
    {
        return InvitationResource::collection(
            $household->invitations()->where('status', 'pending')->with('household')->latest()->get(),
        );
    }

    /**
     * Invite the person with an email address into a household.
     *
     * @throws ValidationException
     */
    public function store(Request $request, Household $household): InvitationResource
    {
        $this->requireManager($request, $household);
        $email = Str::lower($request->validate(['email' => ['required', 'string', 'email', 'max:255']])['email']);

        if ($household->users()->where('email', $email)->exists()) {
            throw ValidationException::withMessages(['email' => __('households.already_member')]);
        }
        if ($household->invitations()->where('email', $email)->where('status', 'pending')->exists()) {
            throw ValidationException::withMessages(['email' => __('households.already_invited')]);
        }

        $invitation = $household->invitations()->create(['email' => $email, 'invited_by' => $request->user()->id]);

        return new InvitationResource($invitation->load('household'));
    }

    /**
     * Take an invitation back.
     */
    public function destroy(Request $request, Invitation $invitation): Response
    {
        $this->requireManager($request, $invitation->household);
        $invitation->delete();

        return response()->noContent();
    }

    /**
     * List the open invitations addressed to the signed-in person.
     */
    public function mine(Request $request): AnonymousResourceCollection
    {
        return InvitationResource::collection(
            Invitation::query()
                ->where('email', Str::lower($request->user()->email))
                ->where('status', 'pending')
                ->with('household')
                ->latest()
                ->get(),
        );
    }

    /**
     * Accept an invitation and join its household.
     */
    public function accept(Request $request, string $invitation): Response
    {
        $invitation = $this->addressedToUser($request, $invitation);

        DB::transaction(function () use ($request, $invitation) {
            $invitation->household->users()->syncWithoutDetaching([$request->user()->id => ['role' => 'member']]);
            $invitation->update(['status' => 'accepted']);
        });

        return response()->noContent();
    }

    /**
     * Decline an invitation.
     */
    public function decline(Request $request, string $invitation): Response
    {
        $this->addressedToUser($request, $invitation)->update(['status' => 'declined']);

        return response()->noContent();
    }

    /**
     * The open invitation with this id, if it is addressed to the person who asks.
     */
    private function addressedToUser(Request $request, string $id): Invitation
    {
        abort_unless(Str::isUuid($id), 404);

        return Invitation::query()
            ->where('email', Str::lower($request->user()->email))
            ->where('status', 'pending')
            ->findOrFail($id);
    }
}
