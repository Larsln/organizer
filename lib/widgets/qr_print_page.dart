import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:barcode/barcode.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'qr_code_widget.dart';

/// Entry representing one Data Matrix code to be printed.
class QrPrintEntry {
  final String data;
  final String label;

  const QrPrintEntry({required this.data, required this.label});
}

/// Generates printable pages with Data Matrix codes.
///
/// Items use small codes (~1 cm label size), cabinets/boxes use standard size.
class QrPrintPage {
  QrPrintPage._();

  /// Renders a Data Matrix code to a PNG image at [pixelSize]×[pixelSize].
  static Future<Uint8List?> renderToImage(String data, double pixelSize) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
        recorder, ui.Rect.fromLTWH(0, 0, pixelSize, pixelSize));

    // White background
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, pixelSize, pixelSize),
      ui.Paint()..color = const Color(0xFFFFFFFF),
    );

    final barcode = Barcode.dataMatrix();
    final elements = barcode.make(data, width: pixelSize, height: pixelSize);
    final paint = ui.Paint()..color = const Color(0xFF000000);

    for (final element in elements) {
      if (element is BarcodeBar && element.black) {
        canvas.drawRect(
          ui.Rect.fromLTWH(
              element.left, element.top, element.width, element.height),
          paint,
        );
      }
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(pixelSize.toInt(), pixelSize.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
  }

  /// Print a single Data Matrix code with a title label.
  static Future<void> printSingle({
    required String data,
    String? title,
  }) async {
    final parsed = QrCodeData.tryParse(data);
    final label = title ?? parsed?.displayLabel ?? data;

    await Printing.layoutPdf(
      name: 'DM_$label',
      onLayout: (PdfPageFormat format) => _buildSinglePage(
        format: format,
        data: data,
        label: label,
        parsed: parsed,
      ),
    );
  }

  /// Print multiple Data Matrix codes in a grid layout.
  static Future<void> printBatch({
    required List<QrPrintEntry> entries,
    String name = 'DM_Batch',
  }) async {
    await Printing.layoutPdf(
      name: name,
      onLayout: (PdfPageFormat format) => _buildBatchPage(
        format: format,
        entries: entries,
      ),
    );
  }

  static Future<Uint8List> _buildSinglePage({
    required PdfPageFormat format,
    required String data,
    required String label,
    QrCodeData? parsed,
  }) async {
    final doc = pw.Document();
    final isItem = parsed?.type == QrEntityType.item;

    // Items: small label (~28pt = ~10mm); containers: larger
    final codeSize = isItem ? 150.0 : 600.0;
    final imgBytes = await renderToImage(data, codeSize);
    if (imgBytes == null) return doc.save();

    final image = pw.MemoryImage(imgBytes);
    final printSize = isItem ? 28.0 : 150.0;

    doc.addPage(
      pw.Page(
        pageFormat: format,
        build: (pw.Context ctx) {
          return pw.Center(
            child: pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              children: [
                if (!isItem) ...[
                  pw.Text(
                    label,
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 12),
                ],
                pw.Image(image, width: printSize, height: printSize),
                pw.SizedBox(height: isItem ? 2 : 8),
                pw.Text(
                  isItem ? label : data,
                  style: pw.TextStyle(
                    fontSize: isItem ? 6 : 10,
                    fontWeight: isItem ? pw.FontWeight.bold : null,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    return doc.save();
  }

  static Future<Uint8List> _buildBatchPage({
    required PdfPageFormat format,
    required List<QrPrintEntry> entries,
  }) async {
    final doc = pw.Document();

    final hasItems = entries.any((e) {
      final p = QrCodeData.tryParse(e.data);
      return p?.type == QrEntityType.item;
    });
    final hasContainers = entries.any((e) {
      final p = QrCodeData.tryParse(e.data);
      return p?.type != QrEntityType.item;
    });

    final columns = hasItems && !hasContainers ? 8 : 3;
    final cellSize = hasItems && !hasContainers ? 28.0 : 100.0;
    final renderSize = hasItems && !hasContainers ? 150.0 : 400.0;
    final fontSize = hasItems && !hasContainers ? 5.0 : 9.0;

    // Pre-render all images
    final images = <int, pw.MemoryImage>{};
    for (var i = 0; i < entries.length; i++) {
      final imgBytes = await renderToImage(entries[i].data, renderSize);
      if (imgBytes != null) {
        images[i] = pw.MemoryImage(imgBytes);
      }
    }

    final usableHeight = format.availableHeight;
    final rowHeight = cellSize + fontSize + 16;
    final rowsPerPage = (usableHeight / rowHeight).floor().clamp(1, 100);
    final entriesPerPage = rowsPerPage * columns;

    for (var pageStart = 0;
        pageStart < entries.length;
        pageStart += entriesPerPage) {
      final pageEnd = (pageStart + entriesPerPage).clamp(0, entries.length);
      final pageEntries = entries.sublist(pageStart, pageEnd);

      doc.addPage(
        pw.Page(
          pageFormat: format,
          build: (pw.Context ctx) {
            return pw.Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (var i = 0; i < pageEntries.length; i++)
                  _buildGridCell(
                    entry: pageEntries[i],
                    image: images[pageStart + i],
                    cellSize: cellSize,
                    fontSize: fontSize,
                  ),
              ],
            );
          },
        ),
      );
    }

    return doc.save();
  }

  static pw.Widget _buildGridCell({
    required QrPrintEntry entry,
    pw.MemoryImage? image,
    required double cellSize,
    required double fontSize,
  }) {
    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        if (image != null)
          pw.Image(image, width: cellSize, height: cellSize)
        else
          pw.Container(
            width: cellSize,
            height: cellSize,
            color: PdfColors.grey300,
          ),
        pw.SizedBox(height: 2),
        pw.SizedBox(
          width: cellSize + 10,
          child: pw.Text(
            entry.label,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: pw.FontWeight.bold,
            ),
            textAlign: pw.TextAlign.center,
            maxLines: 2,
            overflow: pw.TextOverflow.clip,
          ),
        ),
      ],
    );
  }
}
