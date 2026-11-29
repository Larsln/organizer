import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:organizer/theme/app_theme.dart';
import 'package:organizer/widgets/code_badge.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  for (final entry in {'light': AppTheme.light, 'dark': AppTheme.dark}.entries) {
    group('${entry.key} theme', () {
      final theme = entry.value;
      final scheme = theme.colorScheme;
      final colors = theme.extension<OrganizerColors>()!;

      test('body text is readable on every surface (WCAG AA)', () {
        for (final surface in [
          scheme.surface,
          scheme.surfaceContainerLow,
          scheme.surfaceContainer,
        ]) {
          expect(_contrast(scheme.onSurface, surface), greaterThan(4.5));
          expect(
            _contrast(scheme.onSurfaceVariant, surface),
            greaterThan(4.5),
          );
        }
      });

      test('button labels are readable on their fills', () {
        expect(_contrast(scheme.onPrimary, scheme.primary), greaterThan(4.5));
        expect(_contrast(scheme.onError, scheme.error), greaterThan(4.5));
        expect(
          _contrast(scheme.onPrimaryContainer, scheme.primaryContainer),
          greaterThan(4.5),
        );
      });

      test('entity and status colours stand out on cards', () {
        for (final color in [
          colors.cabinet,
          colors.box,
          colors.item,
          colors.inPlace,
          colors.out,
          colors.warning,
        ]) {
          expect(
            _contrast(color, scheme.surfaceContainerLow),
            greaterThan(3.0),
            reason: '$color',
          );
        }
      });
    });
  }

  testWidgets('CodeBadge shows the code in the entity colour', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: Center(
            child: CodeBadge(code: '2S', color: Color(0xFF4A5AA8)),
          ),
        ),
      ),
    );

    final text = tester.widget<Text>(find.text('2S'));
    expect(text.style?.color, const Color(0xFF4A5AA8));
  });
}
