<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Households, the places and things in them, and what happens to the stock.
     */
    public function up(): void
    {
        Schema::create('households', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->string('name');
            // Cabinets, boxes and items of a household share one counter;
            // the number is what their labels carry.
            $table->unsignedInteger('last_number')->default(0);
            $table->timestamps();
        });

        Schema::create('household_user', function (Blueprint $table) {
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('role')->default('member');
            $table->timestamp('joined_at')->useCurrent();
            $table->primary(['household_id', 'user_id']);
        });

        Schema::create('invitations', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->string('email');
            $table->foreignId('invited_by')->nullable()->constrained('users')->nullOnDelete();
            $table->string('status')->default('pending');
            $table->timestamps();
            $table->index(['email', 'status']);
        });

        Schema::create('categories', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->timestamps();
            $table->unique(['household_id', 'name']);
        });

        Schema::create('tags', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->timestamps();
            $table->unique(['household_id', 'name']);
        });

        Schema::create('cabinets', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('number');
            $table->string('title');
            $table->text('description')->default('');
            $table->string('location')->default('');
            $table->timestamps();
            $table->unique(['household_id', 'number']);
        });

        Schema::create('boxes', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('number');
            $table->string('title');
            $table->text('description')->default('');
            // A box stands in a cabinet, sits in another box, or has no fixed place.
            $table->foreignUuid('cabinet_id')->nullable()->constrained()->nullOnDelete();
            $table->uuid('parent_box_id')->nullable();
            $table->timestamps();
            $table->unique(['household_id', 'number']);
        });
        Schema::table('boxes', function (Blueprint $table) {
            $table->foreign('parent_box_id')->references('id')->on('boxes')->nullOnDelete();
        });

        Schema::create('items', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('number');
            $table->string('title');
            $table->text('description')->default('');
            $table->string('external_barcode')->default('');
            $table->timestamps();
            $table->unique(['household_id', 'number']);
            $table->index(['household_id', 'external_barcode']);
        });

        // The stock of an item is the sum of what lies at each of its places.
        // A place may hold zero pieces, so a used-up item keeps its place.
        Schema::create('item_locations', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('item_id')->constrained()->cascadeOnDelete();
            $table->foreignUuid('cabinet_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignUuid('box_id')->nullable()->constrained()->nullOnDelete();
            $table->unsignedInteger('quantity')->default(1);
            $table->timestamps();
        });

        // Named as the framework expects: both sides in alphabetical order.
        foreach (['cabinet_category' => 'cabinets', 'box_category' => 'boxes', 'category_item' => 'items'] as $pivot => $ownerTable) {
            $owner = str_replace(['category', '_'], '', $pivot);
            Schema::create($pivot, function (Blueprint $table) use ($owner, $ownerTable) {
                $table->foreignUuid('category_id')->constrained()->cascadeOnDelete();
                $table->foreignUuid("{$owner}_id")->constrained($ownerTable)->cascadeOnDelete();
                $table->primary(['category_id', "{$owner}_id"]);
            });
        }

        Schema::create('item_tag', function (Blueprint $table) {
            $table->foreignUuid('item_id')->constrained()->cascadeOnDelete();
            $table->foreignUuid('tag_id')->constrained()->cascadeOnDelete();
            $table->primary(['item_id', 'tag_id']);
        });

        Schema::create('item_photos', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('item_id')->constrained()->cascadeOnDelete();
            $table->string('path');
            $table->timestamps();
        });

        // Pieces taken out of their place: for a while, or for good.
        Schema::create('removals', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('item_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->unsignedInteger('quantity');
            $table->boolean('permanent')->default(false);
            // Why the pieces left for good: consumed, gifted, sold, disposed, lost.
            $table->string('reason')->nullable();
            $table->string('note')->default('');
            $table->foreignUuid('cabinet_id')->nullable()->constrained()->nullOnDelete();
            $table->foreignUuid('box_id')->nullable()->constrained()->nullOnDelete();
            $table->timestamp('removed_at')->useCurrent();
        });

        Schema::create('removal_returns', function (Blueprint $table) {
            $table->id();
            $table->foreignUuid('removal_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->unsignedInteger('quantity');
            // The pieces did not come back: the removal was closed because
            // they were booked as gone.
            $table->boolean('written_off')->default(false);
            $table->timestamp('returned_at')->useCurrent();
        });

        Schema::create('box_removals', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('box_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->string('note')->default('');
            $table->timestamp('removed_at')->useCurrent();
            $table->timestamp('returned_at')->nullable();
        });

        // Free properties of items: a household defines a field once.
        Schema::create('field_definitions', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->string('name');
            $table->string('kind');
            $table->string('unit')->default('');
            // Meaning the app attaches to the field; "expiry" feeds "expires soon".
            $table->string('role')->nullable();
            $table->timestamps();
            $table->unique(['household_id', 'name']);
        });

        Schema::create('item_field_values', function (Blueprint $table) {
            $table->foreignUuid('item_id')->constrained()->cascadeOnDelete();
            $table->foreignUuid('field_definition_id')->constrained()->cascadeOnDelete();
            $table->text('value_text')->nullable();
            $table->decimal('value_number', 16, 4)->nullable();
            $table->date('value_date')->nullable();
            $table->boolean('value_bool')->nullable();
            $table->timestamps();
            $table->primary(['item_id', 'field_definition_id']);
            $table->index('value_date');
        });

        // Fields the app asks for on every item of a category.
        Schema::create('category_field_definition', function (Blueprint $table) {
            $table->foreignUuid('category_id')->constrained()->cascadeOnDelete();
            $table->foreignUuid('field_definition_id')->constrained()->cascadeOnDelete();
            $table->primary(['category_id', 'field_definition_id']);
        });
    }

    public function down(): void
    {
        foreach ([
            'category_field_definition', 'item_field_values', 'field_definitions', 'box_removals',
            'removal_returns', 'removals', 'item_photos', 'item_tag', 'category_item', 'box_category',
            'cabinet_category', 'item_locations', 'items', 'boxes', 'cabinets', 'tags', 'categories',
            'invitations', 'household_user', 'households',
        ] as $table) {
            Schema::dropIfExists($table);
        }
    }
};
