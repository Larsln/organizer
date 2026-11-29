import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/services/label_renderer.dart';

/// True if every pixel in the left square (where the code sits) is pure
/// black or pure white, i.e. the modules sit on whole printer dots.
Future<bool> _crisp(ui.Image image) async {
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final side = image.width < image.height ? image.width : image.height;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < side; x++) {
      final v = bytes.getUint8((y * image.width + x) * 4);
      if (v != 0 && v != 255) return false;
    }
  }
  return true;
}

Future<void> _save(ui.Image image, String name) async {
  final dir = Platform.environment['LABEL_SHOT_DIR'];
  if (dir == null) return;
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
}

Future<ui.Image> _label(int tape, LabelFormat format) => LabelRenderer.render(
      data: 'ORG:B:1234',
      code: 'YA',
      title: 'Werkzeugkiste',
      tapeMm: tape,
      format: format,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // With a real font the saved labels show the code as it will be printed.
    final menlo = File('/System/Library/Fonts/Menlo.ttc');
    if (menlo.existsSync()) {
      final loader = FontLoader('Menlo')
        ..addFont(Future.value(ByteData.view(menlo.readAsBytesSync().buffer)));
      await loader.load();
    }
  });

  test('label height matches the printable dots of the tape', () {
    expect(LabelRenderer.heightFor(36), 454);
    expect(LabelRenderer.heightFor(12), 150);
    // Unknown width: nearest narrower tape, so nothing is cut off.
    expect(LabelRenderer.heightFor(20), 234);
    expect(LabelRenderer.heightFor(1), 48);
  });

  for (final tape in [36, 24, 18, 12, 9, 6]) {
    testWidgets('all formats on $tape mm tape', (tester) async {
      await tester.runAsync(() async {
        final full = await _label(tape, LabelFormat.full);
        final code = await _label(tape, LabelFormat.code);
        final mini = await _label(tape, LabelFormat.mini);

        for (final image in [full, code, mini]) {
          expect(image.height, LabelRenderer.heightFor(tape));
        }
        expect(code.width, lessThanOrEqualTo(full.width));
        expect(mini.width, lessThanOrEqualTo(mini.height));
        expect(await _crisp(mini), isTrue);

        if (tape >= LabelRenderer.wideTapeMm) {
          // QR with the code inside: the label is no wider than the tape.
          expect(code.width, lessThanOrEqualTo(code.height));
        } else {
          // Data Matrix with the code next to it.
          expect(code.width, greaterThan(code.height));
          expect(await _crisp(code), isTrue);
        }

        await _save(full, 'full_$tape');
        await _save(code, 'code_$tape');
        await _save(mini, 'mini_$tape');
      });
    });
  }

  testWidgets('a long code still fits into the QR centre', (tester) async {
    await tester.runAsync(() async {
      final image = await LabelRenderer.render(
        data: 'ORG:I:1679615',
        code: 'ZZZZ',
        tapeMm: 24,
        format: LabelFormat.code,
      );
      expect(image.height, 320);
      await _save(image, 'code_24_long');
    });
  });
}
