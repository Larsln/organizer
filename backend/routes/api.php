<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\BoxController;
use App\Http\Controllers\Api\V1\CabinetController;
use App\Http\Controllers\Api\V1\FieldController;
use App\Http\Controllers\Api\V1\HouseholdController;
use App\Http\Controllers\Api\V1\InvitationController;
use App\Http\Controllers\Api\V1\ItemController;
use App\Http\Controllers\Api\V1\LabelController;
use App\Http\Controllers\Api\V1\OfflineController;
use App\Http\Controllers\Api\V1\PhotoController;
use App\Http\Controllers\Api\V1\SearchController;
use App\Http\Controllers\Api\V1\ServerController;
use App\Http\Controllers\Api\V1\StockController;
use App\Http\Middleware\EnsureHouseholdMember;
use App\Http\Middleware\HandleOnce;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function () {
    Route::get('server', ServerController::class);
    Route::post('auth/login', [AuthController::class, 'login'])->middleware('throttle:10,1');
    Route::post('auth/oidc', [AuthController::class, 'oidc'])->middleware('throttle:10,1');
    Route::post('auth/register', [AuthController::class, 'register'])->middleware('throttle:10,1');
    Route::post('auth/forgot-password', [AuthController::class, 'forgotPassword'])->middleware('throttle:5,1');

    // The link carries its own signature, so image views can load it without a token.
    Route::get('photos/{photo}/file', [PhotoController::class, 'file'])->middleware('signed')->name('photos.file');

    Route::middleware(['auth:sanctum', EnsureHouseholdMember::class, HandleOnce::class])->group(function () {
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::get('auth/user', [AuthController::class, 'user']);

        Route::get('invitations', [InvitationController::class, 'mine']);
        Route::post('invitations/{invitation}/accept', [InvitationController::class, 'accept']);
        Route::post('invitations/{invitation}/decline', [InvitationController::class, 'decline']);
        Route::delete('invitations/{invitation}', [InvitationController::class, 'destroy']);

        Route::get('households', [HouseholdController::class, 'index']);
        Route::post('households', [HouseholdController::class, 'store']);

        Route::prefix('households/{household}')->group(function () {
            Route::patch('/', [HouseholdController::class, 'update']);
            Route::delete('/', [HouseholdController::class, 'destroy']);
            Route::post('leave', [HouseholdController::class, 'leave']);
            Route::get('members', [HouseholdController::class, 'members']);
            Route::delete('members/{user}', [HouseholdController::class, 'removeMember']);

            Route::get('invitations', [InvitationController::class, 'index']);
            Route::post('invitations', [InvitationController::class, 'store']);

            Route::get('categories', [LabelController::class, 'categories']);
            Route::post('categories', [LabelController::class, 'storeCategory']);
            Route::get('tags', [LabelController::class, 'tags']);
            Route::post('tags', [LabelController::class, 'storeTag']);

            Route::get('cabinets', [CabinetController::class, 'index']);
            Route::post('cabinets', [CabinetController::class, 'store']);
            Route::get('boxes', [BoxController::class, 'index']);
            Route::post('boxes', [BoxController::class, 'store']);
            Route::get('items', [ItemController::class, 'index']);
            Route::post('items', [ItemController::class, 'store']);

            Route::get('fields', [FieldController::class, 'index']);
            Route::post('fields', [FieldController::class, 'store']);
            Route::get('expiring', [FieldController::class, 'expiring']);

            Route::get('out', [StockController::class, 'out']);
            Route::get('search', SearchController::class);

            Route::get('snapshot', [OfflineController::class, 'snapshot']);
            Route::post('numbers', [OfflineController::class, 'reserveNumbers']);
        });

        Route::delete('categories/{category}', [LabelController::class, 'destroyCategory']);
        Route::delete('tags/{tag}', [LabelController::class, 'destroyTag']);
        Route::post('fields/{field}/categories', [FieldController::class, 'linkCategories']);

        Route::get('cabinets/{cabinet}', [CabinetController::class, 'show']);
        Route::patch('cabinets/{cabinet}', [CabinetController::class, 'update']);
        Route::delete('cabinets/{cabinet}', [CabinetController::class, 'destroy']);
        Route::get('cabinets/{cabinet}/boxes', [BoxController::class, 'inCabinet']);
        Route::get('cabinets/{cabinet}/items', [ItemController::class, 'inCabinet']);

        Route::get('boxes/{box}', [BoxController::class, 'show']);
        Route::patch('boxes/{box}', [BoxController::class, 'update']);
        Route::delete('boxes/{box}', [BoxController::class, 'destroy']);
        Route::get('boxes/{box}/boxes', [BoxController::class, 'inBox']);
        Route::get('boxes/{box}/items', [ItemController::class, 'inBox']);
        Route::post('boxes/{box}/move', [BoxController::class, 'move']);
        Route::post('boxes/{box}/take-out', [BoxController::class, 'takeOut']);
        Route::post('boxes/{box}/put-back', [BoxController::class, 'putBack']);

        Route::get('items/{item}', [ItemController::class, 'show']);
        Route::patch('items/{item}', [ItemController::class, 'update']);
        Route::delete('items/{item}', [ItemController::class, 'destroy']);

        Route::get('items/{item}/locations', [StockController::class, 'locations']);
        Route::get('items/{item}/removals', [StockController::class, 'removals']);
        Route::get('items/{item}/history', [StockController::class, 'history']);
        Route::post('items/{item}/stock', [StockController::class, 'adjust']);
        Route::post('items/{item}/move', [StockController::class, 'move']);
        Route::post('items/{item}/take-out', [StockController::class, 'takeOut']);
        Route::post('items/{item}/put-back', [StockController::class, 'putBack']);

        Route::get('items/{item}/photos', [PhotoController::class, 'index']);
        Route::post('items/{item}/photos', [PhotoController::class, 'store']);
        Route::put('items/{item}/photos/order', [PhotoController::class, 'reorder']);
        Route::delete('photos/{photo}', [PhotoController::class, 'destroy']);

        Route::get('items/{item}/fields', [FieldController::class, 'values']);
        Route::put('items/{item}/fields/{field}', [FieldController::class, 'set']);
        Route::delete('items/{item}/fields/{field}', [FieldController::class, 'unset']);
        Route::put('items/{item}/best-before', [FieldController::class, 'bestBefore']);
    });
});
