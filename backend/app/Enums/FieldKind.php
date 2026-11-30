<?php

namespace App\Enums;

/**
 * The kind of value a free property of an item holds.
 */
enum FieldKind: string
{
    case Text = 'text';
    case Number = 'number';
    case Date = 'date';
    case Boolean = 'boolean';

    /**
     * The column of item_field_values that holds values of this kind.
     */
    public function column(): string
    {
        return match ($this) {
            self::Text => 'value_text',
            self::Number => 'value_number',
            self::Date => 'value_date',
            self::Boolean => 'value_bool',
        };
    }
}
