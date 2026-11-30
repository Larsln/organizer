<?php

namespace App\Enums;

/**
 * Why pieces of an item left the inventory for good.
 */
enum RemovalReason: string
{
    case Consumed = 'consumed';
    case Gifted = 'gifted';
    case Sold = 'sold';
    case Disposed = 'disposed';
    case Lost = 'lost';
}
