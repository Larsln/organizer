import 'package:flutter/material.dart';

import '../models/box.dart';
import '../models/cabinet.dart';
import '../models/item.dart';

/// Parses a hex color string (e.g., "#FF5733" or "FF5733") to a [Color].
Color? _parseColor(String? colorString) {
  if (colorString == null || colorString.isEmpty) return null;
  try {
    final hex = colorString.replaceFirst('#', '');
    if (hex.length == 6) {
      return Color(int.parse('FF$hex', radix: 16));
    } else if (hex.length == 8) {
      return Color(int.parse(hex, radix: 16));
    }
  } catch (_) {}
  return null;
}

/// Base card layout used by all entity card variants.
///
/// Shows a colored circle with the entity number on the left, the
/// title/subtitle in the centre, and a chevron on the right.
class _EntityCardBase extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String number;
  final Color? accentColor;
  final VoidCallback? onTap;

  const _EntityCardBase({
    required this.title,
    this.subtitle,
    required this.number,
    this.accentColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = accentColor ?? theme.colorScheme.primary;

    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            // Colored accent bar
            Container(
              width: 4,
              height: 64,
              color: accent,
            ),
            const SizedBox(width: 10),
            // ID pill badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: accent.withValues(alpha: 0.4), width: 1.5),
              ),
              child: Text(
                number,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Title and subtitle
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Icon(Icons.chevron_right, size: 20),
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

/// A card widget for displaying a cabinet in a list.
class CabinetCard extends StatelessWidget {
  final Cabinet cabinet;
  final VoidCallback? onTap;

  const CabinetCard({
    super.key,
    required this.cabinet,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _EntityCardBase(
      title: cabinet.title,
      subtitle: cabinet.location ?? cabinet.description,
      number: '${cabinet.containerNumber}',
      accentColor: Theme.of(context).colorScheme.tertiary,
      onTap: onTap,
    );
  }
}

/// A card widget for displaying a box in a list.
class BoxCard extends StatelessWidget {
  final ItemBox box;
  final VoidCallback? onTap;

  const BoxCard({
    super.key,
    required this.box,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return _EntityCardBase(
      title: box.title,
      subtitle: box.category ?? box.description,
      number: '${box.containerNumber}',
      accentColor:
          _parseColor(box.color) ?? Theme.of(context).colorScheme.secondary,
      onTap: onTap,
    );
  }
}

/// A card widget for displaying an item in a list.
class ItemCard extends StatelessWidget {
  final Item item;
  final VoidCallback? onTap;

  const ItemCard({
    super.key,
    required this.item,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      if (item.category != null) item.category!,
      if (item.quantity > 1) 'Qty: ${item.quantity}',
    ].join(' · ');

    return _EntityCardBase(
      title: item.title,
      subtitle: subtitle.isNotEmpty ? subtitle : item.description,
      number: '${item.itemNumber}',
      accentColor:
          _parseColor(item.color) ?? Theme.of(context).colorScheme.primary,
      onTap: onTap,
    );
  }
}
