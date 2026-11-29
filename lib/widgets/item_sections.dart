import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:organizer/l10n/app_localizations.dart';

import '../models/item_field.dart';
import '../models/item_history.dart';
import '../models/item_removal.dart';
import '../theme/app_theme.dart';

/// Where one share of an item's stock is.
class StockPlace {
  final String label;
  final String? detail;
  final int inPlace;
  final VoidCallback? onTap;

  const StockPlace({
    required this.label,
    this.detail,
    required this.inPlace,
    this.onTap,
  });
}

/// The stock of an item at a glance: how many are in place out of how many,
/// a bar that shows the share that is out, and where the pieces are.
class StockCard extends StatelessWidget {
  final int total;
  final int out;
  final List<StockPlace> places;
  final VoidCallback onRefill;

  /// Opens putting back what is out; shown on the "out" row.
  final VoidCallback? onReturn;

  const StockCard({
    super.key,
    required this.total,
    required this.out,
    required this.places,
    required this.onRefill,
    this.onReturn,
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = OrganizerColors.of(context);
    final inPlace = (total - out).clamp(0, total);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text('$inPlace', style: theme.textTheme.displaySmall),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    total == 0
                        ? l.stockEmpty
                        : l.stockInPlace(inPlace, total).replaceFirst(
                            '$inPlace ', ''),
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
                TextButton(onPressed: onRefill, child: Text(l.stockRefill)),
              ],
            ),
            if (total > 0) ...[
              const SizedBox(height: 12),
              _StockBar(
                total: total,
                out: out,
                inColor: scheme.primary,
                outColor: colors.out,
                label: '${l.stockInPlace(inPlace, total)}, ${l.stockOut} $out',
              ),
            ],
            if (places.isNotEmpty || out > 0) const SizedBox(height: 12),
            for (final place in places)
              _PlaceRow(
                color: scheme.primary,
                label: place.label,
                detail: place.detail,
                amount: '${place.inPlace}',
                onTap: place.onTap,
              ),
            if (out > 0)
              _PlaceRow(
                color: colors.out,
                label: l.stockOut,
                amount: '$out',
                amountColor: colors.out,
                onTap: onReturn,
              ),
          ],
        ),
      ),
    );
  }
}

class _StockBar extends StatelessWidget {
  final int total;
  final int out;
  final Color inColor;
  final Color outColor;
  final String label;

  const _StockBar({
    required this.total,
    required this.out,
    required this.inColor,
    required this.outColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final inPlace = (total - out).clamp(0, total);
    // One segment per piece while they stay readable, two shares otherwise.
    final segments = total <= 12
        ? [
            for (var i = 0; i < total; i++)
              (flex: 1, color: i < inPlace ? inColor : outColor),
          ]
        : [
            if (inPlace > 0) (flex: inPlace, color: inColor),
            if (out > 0) (flex: out, color: outColor),
          ];
    return Semantics(
      label: label,
      child: SizedBox(
        height: 10,
        child: Row(
          // Without this the segments have no height of their own.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, s) in segments.indexed) ...[
              if (index > 0) const SizedBox(width: 4),
              Expanded(
                flex: s.flex,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: s.color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  final Color color;
  final String label;
  final String? detail;
  final String amount;
  final Color? amountColor;
  final VoidCallback? onTap;

  const _PlaceRow({
    required this.color,
    required this.label,
    this.detail,
    required this.amount,
    this.amountColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: [
                    if (detail != null)
                      TextSpan(
                          text: '  $detail', style: TextStyle(color: muted)),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            Text(
              amount,
              style: theme.textTheme.titleMedium?.copyWith(color: amountColor),
            ),
            if (onTap != null) Icon(Icons.chevron_right, size: 20, color: muted),
          ],
        ),
      ),
    );
  }
}

/// A titled section with an optional action on the right.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 0, 4),
      child: Row(
        children: [
          Expanded(
            child:
                Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

/// The free properties of an item, plus the ones its categories ask for
/// that have no value yet.
class FieldsCard extends StatelessWidget {
  final List<ItemFieldValue> values;
  final List<FieldDefinition> suggested;
  final ValueChanged<ItemFieldValue> onEdit;
  final ValueChanged<FieldDefinition> onFill;

  const FieldsCard({
    super.key,
    required this.values,
    required this.suggested,
    required this.onEdit,
    required this.onFill,
  });

  String _display(BuildContext context, ItemFieldValue value) {
    final l = AppLocalizations.of(context)!;
    return switch (value.field.kind) {
      FieldKind.text => value.text ?? '',
      FieldKind.number => value.numberText,
      FieldKind.date => value.date == null
          ? ''
          : DateFormat.yMd(l.localeName).format(value.date!),
      FieldKind.boolean => value.boolean == true ? l.fieldYes : l.fieldNo,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    if (values.isEmpty && suggested.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(l.fieldsEmpty,
            style: theme.textTheme.bodyMedium?.copyWith(color: muted)),
      );
    }

    final rows = <Widget>[
      for (final value in values)
        _FieldRow(
          name: value.field.name,
          value: _display(context, value),
          onTap: () => onEdit(value),
        ),
      for (final field in suggested)
        _FieldRow(
          name: field.name,
          value: l.fieldSuggested,
          valueColor: theme.colorScheme.primary,
          onTap: () => onFill(field),
        ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 16),
            row,
          ],
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  final String name;
  final String value;
  final Color? valueColor;
  final VoidCallback onTap;

  const _FieldRow({
    required this.name,
    required this.value,
    this.valueColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(color: valueColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What happened to an item, newest first.
class HistoryCard extends StatelessWidget {
  final List<ItemHistoryEntry> entries;

  const HistoryCard({super.key, required this.entries});

  static String reasonLabel(AppLocalizations l, RemovalReason reason) =>
      switch (reason) {
        RemovalReason.consumed => l.reasonConsumed,
        RemovalReason.gifted => l.reasonGifted,
        RemovalReason.sold => l.reasonSold,
        RemovalReason.disposed => l.reasonDisposed,
        RemovalReason.lost => l.reasonLost,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = OrganizerColors.of(context);
    final dates = DateFormat.yMMMd(l.localeName);

    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(l.historyEmpty,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: scheme.onSurfaceVariant)),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (index, entry) in entries.indexed) ...[
            if (index > 0) const Divider(height: 1, indent: 72),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    child: Text(
                      switch (entry.kind) {
                        HistoryKind.takenOut => '${entry.quantity}',
                        HistoryKind.returned => '+${entry.quantity}',
                        HistoryKind.gone => '−${entry.quantity}',
                      },
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: switch (entry.kind) {
                          HistoryKind.takenOut => colors.out,
                          HistoryKind.returned => colors.inPlace,
                          HistoryKind.gone => scheme.onSurfaceVariant,
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            switch (entry.kind) {
                              HistoryKind.takenOut => l.historyOutBack,
                              HistoryKind.returned => l.historyReturned,
                              HistoryKind.gone => entry.reason == null
                                  ? l.historyGone
                                  : reasonLabel(l, entry.reason!),
                            },
                            if (entry.note.isNotEmpty) entry.note,
                          ].join(' · '),
                          style: theme.textTheme.bodyLarge,
                        ),
                        Text(
                          dates.format(entry.at.toLocal()),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
