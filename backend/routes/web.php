<?php

use App\Http\Controllers\PasswordResetController;
use Illuminate\Support\Facades\Route;

// The app is the interface; the server only shows the page a password-reset mail links to.
Route::get('/', fn () => response()->json(['name' => config('app.name')]));
Route::get('reset-password/{token}', [PasswordResetController::class, 'show'])->name('password.reset');
Route::post('reset-password', [PasswordResetController::class, 'update'])->middleware('throttle:10,1');
