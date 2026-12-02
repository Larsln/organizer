<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * An account knows the person at the identity provider by their subject.
     * Accounts that only ever sign in there have no password. A local account
     * is taken over by the provider's account with the same email address
     * only once an administrator released it for that.
     */
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('password')->nullable()->change();
            $table->string('oidc_sub')->nullable()->unique()->after('password');
            $table->boolean('oidc_link_allowed')->default(false)->after('oidc_sub');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn(['oidc_sub', 'oidc_link_allowed']);
        });
    }
};
