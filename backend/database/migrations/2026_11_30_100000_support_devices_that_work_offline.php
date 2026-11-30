<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * A device that works without a connection creates things on its own and
     * sends them later.
     */
    public function up(): void
    {
        // Label numbers a person took in advance, so a device can number new
        // things while it is offline.
        Schema::create('number_reservations', function (Blueprint $table) {
            $table->id();
            $table->foreignUuid('household_id')->constrained()->cascadeOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('first');
            $table->unsignedInteger('last');
            $table->timestamp('created_at')->useCurrent();
            $table->index(['household_id', 'user_id']);
        });

        // Changes that carried a key and went through. A device that never saw
        // the answer sends the change again; the key tells that it is done.
        Schema::create('handled_requests', function (Blueprint $table) {
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->string('key', 64);
            $table->timestamp('created_at')->useCurrent();
            $table->primary(['user_id', 'key']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('handled_requests');
        Schema::dropIfExists('number_reservations');
    }
};
