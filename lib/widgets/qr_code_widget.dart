import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';

/// Determines the entity type encoded in the data matrix code.
enum QrEntityType {
  cabinet,
  box,
  item;

  static QrEntityType? fromPrefix(String prefix) {
    return switch (prefix) {
      'C' => QrEntityType.cabinet,
      'B' => QrEntityType.box,
      'I' => QrEntityType.item,
      _ => null,
    };
  }

  String get prefix => switch (this) {
        QrEntityType.cabinet => 'C',
        QrEntityType.box => 'B',
        QrEntityType.item => 'I',
      };

  String get label => switch (this) {
        QrEntityType.cabinet => 'Cabinet',
        QrEntityType.box => 'Box',
        QrEntityType.item => 'Item',
      };
}

/// Parses a data matrix code string in the format "ORG:{type}:{number}".
class QrCodeData {
  final QrEntityType type;
  final String number;

  const QrCodeData({required this.type, required this.number});

  String get raw => 'ORG:${type.prefix}:$number';

  String get displayLabel => '${type.label} #$number';

  static QrCodeData? tryParse(String data) {
    final parts = data.split(':');
    if (parts.length != 3 || parts[0] != 'ORG') return null;
    final type = QrEntityType.fromPrefix(parts[1]);
    if (type == null) return null;
    return QrCodeData(type: type, number: parts[2]);
  }

  static QrCodeData cabinet(int containerNumber) =>
      QrCodeData(type: QrEntityType.cabinet, number: containerNumber.toString());

  static QrCodeData box(int containerNumber) =>
      QrCodeData(type: QrEntityType.box, number: containerNumber.toString());

  static QrCodeData item(String itemNumber) =>
      QrCodeData(type: QrEntityType.item, number: itemNumber);
}

/// Renders a Data Matrix code for the given data string.
///
/// Items use a compact size (~1 cm), cabinets/boxes use a standard size.
/// Actions (print/share) are intentionally excluded — access them via the
/// three-dot menu on the detail screen.
class QrCodeWidget extends StatelessWidget {
  final String data;
  final double? size;
  final bool showLabel;

  const QrCodeWidget({
    super.key,
    required this.data,
    this.size,
    this.showLabel = true,
  });

  double get _effectiveSize {
    if (size != null) return size!;
    final parsed = QrCodeData.tryParse(data);
    return parsed?.type == QrEntityType.item ? 80 : 200;
  }

  @override
  Widget build(BuildContext context) {
    final parsed = QrCodeData.tryParse(data);
    final codeSize = _effectiveSize;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        BarcodeWidget(
          barcode: Barcode.dataMatrix(),
          data: data,
          width: codeSize,
          height: codeSize,
          drawText: false,
          color: Colors.black,
          backgroundColor: Colors.white,
          padding: const EdgeInsets.all(4),
        ),
        if (showLabel && parsed != null) ...[
          const SizedBox(height: 4),
          Text(
            parsed.displayLabel,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
