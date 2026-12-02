<?php

namespace App\Services\Auth;

use RuntimeException;

/**
 * An ID token the server cannot trust.
 */
class InvalidIdTokenException extends RuntimeException {}
