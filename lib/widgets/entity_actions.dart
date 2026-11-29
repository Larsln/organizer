import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:organizer/l10n/app_localizations.dart';

import '../models/box.dart';
import '../models/item.dart';
import '../services/brother_print_service.dart';
import '../utils/id_format.dart';
import 'brother_print_sheet.dart';
import 'move_sheet.dart';
import 'qr_print_page.dart';

/// Prints the label of a cabinet, box or item: straight to the Brother
/// printer where that is available, as a PDF everywhere else.
Future<void> printEntityLabel(
  BuildContext context, {
  required String data,
  required String code,
  required String title,
  bool isItem = false,
}) {
  if (BrotherPrintService.isSupported) {
    return BrotherPrintSheet.show(
      context,
      data: data,
      code: code,
      title: title,
      isItem: isItem,
    );
  }
  return QrPrintPage.printSingle(data: data, title: title);
}

/// The two actions every detail screen keeps under the thumb: a secondary one
/// on the left and the main one filling the rest.
class DetailActionBar extends StatelessWidget {
  /// An optional square button on the far left, e.g. the plus.
  final Widget? leading;
  final Widget secondary;
  final Widget primary;

  const DetailActionBar({
    super.key,
    this.leading,
    required this.secondary,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            secondary,
            SizedBox(width: leading != null ? 10 : 12),
            Expanded(child: primary),
          ],
        ),
      ),
    );
  }
}

/// Long-press menu of a box card.
void showBoxActions(
  BuildContext context,
  ItemBox box, {
  required VoidCallback onChanged,
  VoidCallback? onDelete,
}) {
  final l = AppLocalizations.of(context)!;
  final error = Theme.of(context).colorScheme.error;
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.drive_file_move_outline),
            title: Text(l.moveItem),
            onTap: () async {
              Navigator.of(ctx).pop();
              if (await moveBoxWithSheet(context, box)) onChanged();
            },
          ),
          ListTile(
            leading: const Icon(Icons.print_outlined),
            title: Text(l.brotherPrintLabel),
            onTap: () {
              Navigator.of(ctx).pop();
              printEntityLabel(
                context,
                data: 'ORG:B:${box.containerNumber}',
                code: containerAlphaCode(box.containerNumber),
                title: box.title,
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(l.edit),
            onTap: () async {
              Navigator.of(ctx).pop();
              await context.push('/boxes/${box.id}/edit');
              onChanged();
            },
          ),
          if (onDelete != null)
            ListTile(
              leading: Icon(Icons.delete_outline, color: error),
              title: Text(l.delete, style: TextStyle(color: error)),
              onTap: () {
                Navigator.of(ctx).pop();
                onDelete();
              },
            ),
        ],
      ),
    ),
  );
}

/// Long-press menu of an item card.
void showItemActions(
  BuildContext context,
  Item item, {
  required VoidCallback onChanged,
}) {
  final l = AppLocalizations.of(context)!;
  showModalBottomSheet<void>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.drive_file_move_outline),
            title: Text(l.moveItem),
            onTap: () async {
              Navigator.of(ctx).pop();
              if (await moveItemWithSheet(context, item)) onChanged();
            },
          ),
          ListTile(
            leading: const Icon(Icons.print_outlined),
            title: Text(l.brotherPrintLabel),
            onTap: () {
              Navigator.of(ctx).pop();
              printEntityLabel(
                context,
                data: 'ORG:I:${item.itemNumber}',
                code: toAlphaCode(item.itemNumber),
                title: item.title,
                isItem: true,
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(l.edit),
            onTap: () async {
              Navigator.of(ctx).pop();
              await context.push('/items/${item.id}/edit');
              onChanged();
            },
          ),
        ],
      ),
    ),
  );
}
