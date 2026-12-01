<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * People arrange the photos of an item; the first one is the one lists show.
     */
    public function up(): void
    {
        Schema::table('item_photos', function (Blueprint $table) {
            $table->unsignedInteger('position')->default(0);
        });

        // Until now the order was the order of arrival.
        $position = [];
        foreach (DB::table('item_photos')->orderBy('created_at')->orderBy('id')->get(['id', 'item_id']) as $photo) {
            $position[$photo->item_id] = ($position[$photo->item_id] ?? -1) + 1;
            DB::table('item_photos')->where('id', $photo->id)->update(['position' => $position[$photo->item_id]]);
        }
    }

    public function down(): void
    {
        Schema::table('item_photos', function (Blueprint $table) {
            $table->dropColumn('position');
        });
    }
};
