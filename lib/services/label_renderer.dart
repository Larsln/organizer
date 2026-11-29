import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:barcode/barcode.dart';
import 'package:flutter/painting.dart';

/// What a printed label shows.
enum LabelFormat {
  /// Code with the short code and the title.
  full,

  /// Code with the short code, no title.
  code,

  /// Only a Data Matrix code, as small as the tape allows.
  mini,
}

/// Draws the label for a Brother TZe tape as a black-and-white bitmap.
///
/// The design depends on the tape that is loaded:
///
/// ```
/// wide tape (18 mm and up)        narrow tape (12 mm and below)
/// ┌───────────┐                   ┌────┐
/// │ ▓▓ ░░ ▓▓  │  QR code with     │ ▓▓ │ A1B  Title
/// │ ░░ A1B ░░ │  the short code   └────┘
/// │ ▓▓ ░░ ░▓  │  in its centre    Data Matrix, short code and
/// └───────────┘                   title in one line
///     Title
/// ```
///
/// A wide tape has room for a QR code whose error correction survives a
/// number printed into its centre, so the label stays compact. On a narrow
/// tape that number would be unreadably small, so it goes next to a Data
/// Matrix code, which needs fewer and therefore larger modules.
///
/// The bitmap is as high as the tape's printable area on a 360 dpi print head
/// (PT-E920BT, PT-P910BT, PT-P900 family), so those printers do not have to
/// rescale it and the modules stay sharp. Other models get it fitted to the
/// tape by the SDK. Its width runs along the tape.
class LabelRenderer {
  LabelRenderer._();

  /// Tapes from this width on get the QR design.
  static const wideTapeMm = 18;

  /// Printable dots across the tape for each TZe width in millimetres.
  static const Map<int, int> _printableDots = {
    4: 48, // 3.5 mm
    6: 64,
    9: 106,
    12: 150,
    18: 234,
    24: 320,
    36: 454,
  };

  /// Dots across the tape for [tapeMm], falling back to the nearest
  /// narrower tape so nothing is cut off.
  static int heightFor(int tapeMm) {
    final widths = _printableDots.keys.toList()..sort();
    var best = widths.first;
    for (final w in widths) {
      if (w <= tapeMm) best = w;
    }
    return _printableDots[best]!;
  }

  /// Renders the label and returns it as PNG.
  ///
  /// [data] goes into the scannable code, [code] is the short code a person
  /// reads and types, [title] is printed only with [LabelFormat.full].
  static Future<Uint8List> renderPng({
    required String data,
    required String code,
    String? title,
    required int tapeMm,
    LabelFormat format = LabelFormat.full,
  }) async {
    final image = await render(
      data: data,
      code: code,
      title: title,
      tapeMm: tapeMm,
      format: format,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  static Future<ui.Image> render({
    required String data,
    required String code,
    String? title,
    required int tapeMm,
    LabelFormat format = LabelFormat.full,
  }) {
    final height = heightFor(tapeMm).toDouble();
    final shownTitle =
        format == LabelFormat.full && title != null && title.isNotEmpty
            ? title
            : null;

    if (format == LabelFormat.mini) return _mini(data, height);
    if (tapeMm >= wideTapeMm) return _wide(data, code, shownTitle, height);
    return _narrow(data, code, shownTitle, height);
  }

  /// Only the Data Matrix code.
  static Future<ui.Image> _mini(String data, double height) {
    final matrix = _Matrix.dataMatrix(data, height.floor());
    return _draw(matrix.size, height, (canvas) {
      matrix.paint(canvas, ui.Offset(0, _centre(height, matrix.size)));
    });
  }

  /// QR code with the short code in its centre, title underneath.
  static Future<ui.Image> _wide(
      String data, String code, String? title, double height) {
    final titleSize = (height * 0.15).roundToDouble();
    var titlePainter = title == null ? null : _text(title, size: titleSize);
    final titleHeight = titlePainter?.height ?? 0;

    final matrix = _Matrix.qr(data, (height - titleHeight).floor());
    if (title != null) {
      titlePainter =
          _text(title, size: titleSize, maxWidth: matrix.size * 2.2);
    }
    final width = titlePainter != null && titlePainter.width > matrix.size
        ? titlePainter.width.ceilToDouble()
        : matrix.size;

    return _draw(width, height, (canvas) {
      final origin = ui.Offset(
        _centre(width, matrix.size),
        _centre(height - titleHeight, matrix.size),
      );
      matrix.paint(canvas, origin);

      // The badge covers whole modules in the centre of the symbol.
      final badge = matrix.centreBadge.shift(origin);
      canvas.drawRect(
          badge, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
      var codePainter = _text(code, size: badge.height * 0.86, mono: true);
      if (codePainter.width > badge.width * 0.92) {
        codePainter = _text(
          code,
          size: badge.height * 0.86 * badge.width * 0.92 / codePainter.width,
          mono: true,
        );
      }
      codePainter.paint(
        canvas,
        ui.Offset(
          badge.left + (badge.width - codePainter.width) / 2,
          badge.top + (badge.height - codePainter.height) / 2,
        ),
      );

      titlePainter?.paint(
        canvas,
        ui.Offset((width - titlePainter.width) / 2, height - titleHeight),
      );
    });
  }

  /// Data Matrix code, short code and title next to each other.
  static Future<ui.Image> _narrow(
      String data, String code, String? title, double height) {
    final matrix = _Matrix.dataMatrix(data, height.floor());
    final gap = (height * 0.14).roundToDouble();
    final codePainter = _text(code, size: height * 0.74, mono: true);
    final titlePainter = title == null
        ? null
        : _text(title, size: height * 0.52, maxWidth: height * 7);

    final width = (matrix.size +
            gap +
            codePainter.width +
            (titlePainter == null ? 0 : gap + titlePainter.width) +
            gap)
        .ceilToDouble();

    return _draw(width, height, (canvas) {
      matrix.paint(canvas, ui.Offset(0, _centre(height, matrix.size)));
      final left = matrix.size + gap;
      codePainter.paint(
          canvas, ui.Offset(left, (height - codePainter.height) / 2));
      titlePainter?.paint(
        canvas,
        ui.Offset(left + codePainter.width + gap,
            (height - titlePainter.height) / 2),
      );
    });
  }

  static double _centre(double space, double size) =>
      ((space - size) / 2).floorToDouble();

  static Future<ui.Image> _draw(
      double width, double height, void Function(ui.Canvas) paint) async {
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, width, height));
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, width, height),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    paint(canvas);
    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    picture.dispose();
    return image;
  }

  static TextPainter _text(
    String text, {
    required double size,
    bool mono = false,
    double maxWidth = double.infinity,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const ui.Color(0xFF000000),
          fontSize: size,
          height: 1.1,
          fontWeight: FontWeight.w700,
          fontFamily: mono ? 'Menlo' : null,
          fontFamilyFallback: mono ? const ['RobotoMono', 'monospace'] : null,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    );
    painter.layout(maxWidth: maxWidth);
    return painter;
  }
}

/// A 2D code laid out on whole printer dots, quiet zone included.
class _Matrix {
  final List<ui.Rect> _bars;

  /// Edge length in dots including the quiet zone.
  final double size;
  final int _modules;
  final double _dotsPerModule;
  final double _quiet;

  _Matrix._(this._bars, this.size, this._modules, this._dotsPerModule,
      this._quiet);

  /// Smallest QR version used for labels. Version 3 with error correction
  /// level H can lose 22 of its 70 codewords, which leaves room for the
  /// centre badge, and its alignment pattern sits outside the centre.
  static const _qrVersion = 3;

  factory _Matrix.dataMatrix(String data, int maxSize) {
    final barcode = Barcode.dataMatrix();

    // Lay the code out once at an arbitrary size to learn its module count.
    const probe = 1000.0;
    var smallest = probe;
    for (final e in barcode.make(data, width: probe, height: probe)) {
      if (e is BarcodeBar && e.black && e.width < smallest) smallest = e.width;
    }
    return _Matrix._layout(
        barcode, data, (probe / smallest).round(), maxSize, quietModules: 1);
  }

  factory _Matrix.qr(String data, int maxSize) {
    for (var version = _qrVersion; version <= 10; version++) {
      try {
        final barcode = Barcode.qrCode(
          typeNumber: version,
          errorCorrectLevel: BarcodeQRCorrectionLevel.high,
        );
        return _Matrix._layout(barcode, data, 17 + 4 * version, maxSize,
            quietModules: 2);
      } on Exception {
        // Data too long for this version: try the next larger one.
      }
    }
    throw ArgumentError.value(data, 'data', 'too long for a label QR code');
  }

  factory _Matrix._layout(
    Barcode barcode,
    String data,
    int modules,
    int maxSize, {
    required int quietModules,
  }) {
    final dotsPerModule =
        (maxSize ~/ (modules + 2 * quietModules)).clamp(1, 1000);
    final inner = (modules * dotsPerModule).toDouble();
    final quiet = (quietModules * dotsPerModule).toDouble();

    final bars = <ui.Rect>[];
    for (final e in barcode.make(data, width: inner, height: inner)) {
      if (e is BarcodeBar && e.black) {
        bars.add(ui.Rect.fromLTRB(
          quiet + e.left.roundToDouble(),
          quiet + e.top.roundToDouble(),
          quiet + (e.left + e.width).roundToDouble(),
          quiet + (e.top + e.height).roundToDouble(),
        ));
      }
    }
    return _Matrix._(
        bars, inner + 2 * quiet, modules, dotsPerModule.toDouble(), quiet);
  }

  /// The area in the middle that may be covered: about 38 % of the width
  /// and 24 % of the height, snapped to whole modules.
  ui.Rect get centreBadge {
    int odd(double v) {
      final n = v.round();
      return n.isOdd ? n : n + 1;
    }

    final w = odd(_modules * 0.38);
    final h = odd(_modules * 0.24);
    final left = _quiet + ((_modules - w) ~/ 2) * _dotsPerModule;
    final top = _quiet + ((_modules - h) ~/ 2) * _dotsPerModule;
    return ui.Rect.fromLTWH(left, top, w * _dotsPerModule, h * _dotsPerModule);
  }

  void paint(ui.Canvas canvas, ui.Offset origin) {
    final paint = ui.Paint()
      ..color = const ui.Color(0xFF000000)
      ..isAntiAlias = false;
    for (final bar in _bars) {
      canvas.drawRect(bar.shift(origin), paint);
    }
  }
}
