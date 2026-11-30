<?php

namespace Tests\Feature\Api;

use App\Models\Household;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class HouseholdApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_a_new_household_belongs_to_its_creator_and_has_starter_categories(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $id = $this->postJson('/api/v1/households', ['name' => 'Zuhause'], ['Accept-Language' => 'de-DE'])
            ->assertCreated()
            ->assertJsonPath('data.role', 'owner')
            ->assertJsonPath('data.hide_empty_items', false)
            ->json('data.id');

        $this->getJson('/api/v1/households')->assertJsonPath('data.0.name', 'Zuhause');
        $this->getJson("/api/v1/households/{$id}/categories")
            ->assertOk()
            ->assertJsonCount(15, 'data')
            ->assertJsonPath('data.0.name', 'Auto');
    }

    public function test_starter_categories_follow_the_language_of_the_request(): void
    {
        Sanctum::actingAs(User::factory()->create());

        $id = $this->postJson('/api/v1/households', ['name' => 'Home'], ['Accept-Language' => 'en-GB'])->json('data.id');

        $this->getJson("/api/v1/households/{$id}/categories")->assertJsonPath('data.0.name', 'Bathroom');
    }

    public function test_strangers_see_nothing_of_a_household(): void
    {
        $household = $this->signInWithHousehold();
        $cabinet = $this->create($household, 'cabinets', ['title' => 'Regal']);
        $item = $this->create($household, 'items', ['title' => 'Hammer', 'cabinet_id' => $cabinet['id']]);

        Sanctum::actingAs(User::factory()->create());

        $this->getJson('/api/v1/households')->assertJsonCount(0, 'data');
        $this->getJson("/api/v1/households/{$household->id}/cabinets")->assertNotFound();
        $this->getJson("/api/v1/cabinets/{$cabinet['id']}")->assertNotFound();
        $this->getJson("/api/v1/items/{$item['id']}")->assertNotFound();
        $this->patchJson("/api/v1/items/{$item['id']}", ['title' => 'Meins'])->assertNotFound();
        $this->postJson("/api/v1/items/{$item['id']}/take-out", ['quantity' => 1])->assertNotFound();
        $this->deleteJson("/api/v1/households/{$household->id}")->assertNotFound();
    }

    public function test_places_of_another_household_cannot_be_used(): void
    {
        $other = $this->signInWithHousehold('Fremd');
        $foreignCabinet = $this->create($other, 'cabinets', ['title' => 'Fremder Schrank']);

        $mine = $this->signInWithHousehold();

        $this->postJson("/api/v1/households/{$mine->id}/items", ['title' => 'Hammer', 'cabinet_id' => $foreignCabinet['id']])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('cabinet_id');
        $this->postJson("/api/v1/households/{$mine->id}/boxes", ['title' => 'Kiste', 'cabinet_id' => $foreignCabinet['id']])
            ->assertUnprocessable();
    }

    public function test_only_managers_rename_and_only_the_owner_deletes(): void
    {
        $owner = User::factory()->create();
        $household = $this->householdOf($owner);
        $member = User::factory()->create();
        $household->users()->attach($member, ['role' => 'member']);

        Sanctum::actingAs($member);
        $this->patchJson("/api/v1/households/{$household->id}", ['name' => 'Anders'])->assertForbidden();
        $this->deleteJson("/api/v1/households/{$household->id}")->assertForbidden();
        $this->deleteJson("/api/v1/households/{$household->id}/members/{$owner->id}")->assertForbidden();

        Sanctum::actingAs($owner);
        $this->patchJson("/api/v1/households/{$household->id}", ['name' => 'Anders'])->assertOk()->assertJsonPath('data.name', 'Anders');
        $this->getJson("/api/v1/households/{$household->id}/members")->assertJsonCount(2, 'data');
        $this->deleteJson("/api/v1/households/{$household->id}/members/{$member->id}")->assertNoContent();
        $this->getJson("/api/v1/households/{$household->id}/members")->assertJsonCount(1, 'data');
        $this->deleteJson("/api/v1/households/{$household->id}")->assertNoContent();
        $this->assertNull(Household::find($household->id));
    }

    public function test_an_invitation_lets_the_invited_person_join(): void
    {
        $household = $this->signInWithHousehold();
        $guest = User::factory()->create(['email' => 'guest@example.com']);

        $this->postJson("/api/v1/households/{$household->id}/invitations", ['email' => 'Guest@Example.com'])
            ->assertCreated()
            ->assertJsonPath('data.email', 'guest@example.com');
        $this->postJson("/api/v1/households/{$household->id}/invitations", ['email' => 'guest@example.com'])
            ->assertUnprocessable();
        $this->getJson("/api/v1/households/{$household->id}/invitations")->assertJsonCount(1, 'data');

        // Somebody else cannot take the invitation.
        Sanctum::actingAs(User::factory()->create());
        $this->getJson('/api/v1/invitations')->assertJsonCount(0, 'data');

        Sanctum::actingAs($guest);
        $invitation = $this->getJson('/api/v1/invitations')
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.household_name', 'Zuhause')
            ->json('data.0.id');
        $this->getJson("/api/v1/households/{$household->id}/cabinets")->assertNotFound();

        $this->postJson("/api/v1/invitations/{$invitation}/accept")->assertNoContent();

        $this->getJson("/api/v1/households/{$household->id}/cabinets")->assertOk();
        $this->getJson('/api/v1/households')->assertJsonPath('data.0.role', 'member');
        $this->getJson('/api/v1/invitations')->assertJsonCount(0, 'data');
        $this->postJson("/api/v1/invitations/{$invitation}/accept")->assertNotFound();
    }

    public function test_an_invitation_can_be_declined_or_taken_back(): void
    {
        $household = $this->signInWithHousehold();
        $first = $this->create($household, 'invitations', ['email' => 'a@example.com']);
        $second = $this->create($household, 'invitations', ['email' => 'b@example.com']);

        $this->deleteJson("/api/v1/invitations/{$first['id']}")->assertNoContent();

        Sanctum::actingAs(User::factory()->create(['email' => 'b@example.com']));
        $this->postJson("/api/v1/invitations/{$second['id']}/decline")->assertNoContent();
        $this->getJson('/api/v1/invitations')->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/households')->assertJsonCount(0, 'data');
    }

    public function test_when_the_owner_leaves_the_oldest_member_takes_over(): void
    {
        $owner = User::factory()->create();
        $household = $this->householdOf($owner);
        $member = User::factory()->create();
        $household->users()->attach($member, ['role' => 'member', 'joined_at' => now()->addMinute()]);

        Sanctum::actingAs($owner);
        $this->postJson("/api/v1/households/{$household->id}/leave")->assertNoContent();
        $this->assertSame('owner', $household->roleOf($member));

        Sanctum::actingAs($member);
        $this->postJson("/api/v1/households/{$household->id}/leave")->assertNoContent();
        $this->assertNull(Household::find($household->id));
    }

    public function test_categories_and_tags_are_added_and_removed(): void
    {
        $household = $this->signInWithHousehold();

        $category = $this->create($household, 'categories', ['name' => ' Camping ']);
        $this->assertSame('Camping', $category['name']);
        $this->postJson("/api/v1/households/{$household->id}/categories", ['name' => 'camping'])->assertUnprocessable();
        $tag = $this->create($household, 'tags', ['name' => 'geliehen']);

        $item = $this->create($household, 'items', ['title' => 'Zelt', 'categories' => ['Camping']]);
        $this->assertSame(['Camping'], $item['categories']);
        $this->patchJson("/api/v1/items/{$item['id']}", ['tags' => ['geliehen']])->assertJsonPath('data.tags', ['geliehen']);

        $this->deleteJson("/api/v1/categories/{$category['id']}")->assertNoContent();
        $this->deleteJson("/api/v1/tags/{$tag['id']}")->assertNoContent();
        $this->getJson("/api/v1/items/{$item['id']}")->assertJsonPath('data.categories', [])->assertJsonPath('data.tags', []);
    }
}
