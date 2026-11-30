<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * An item whose last piece is gone either stays in the lists as empty or
     * leaves them. Each item says which; the household says what new items start with.
     */
    public function up(): void
    {
        Schema::table('items', function (Blueprint $table) {
            $table->boolean('hide_when_empty')->default(false);
        });
        Schema::table('households', function (Blueprint $table) {
            $table->boolean('hide_empty_items')->default(false);
        });
    }

    public function down(): void
    {
        Schema::table('items', fn (Blueprint $table) => $table->dropColumn('hide_when_empty'));
        Schema::table('households', fn (Blueprint $table) => $table->dropColumn('hide_empty_items'));
    }
};
