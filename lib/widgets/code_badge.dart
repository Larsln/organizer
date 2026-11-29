import 'package:flutter/material.dart';

/// The alphanumeric code of a cabinet, box or item, styled like the printed
/// label that sticks on the real thing: monospace, tinted, clearly bordered.
class CodeBadge extends StatelessWidget {
  final String code;
  final Color? color;
  final bool large;

  const CodeBadge({
    super.key,
    required this.code,
    this.color,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = color ?? theme.colorScheme.primary;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 10 : 7,
        vertical: large ? 4 : 2,
      ),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(large ? 8 : 6),
        border: Border.all(color: tint.withValues(alpha: 0.35)),
      ),
      child: Text(
        code,
        style: (large ? theme.textTheme.titleSmall : theme.textTheme.labelMedium)
            ?.copyWith(
          color: tint,
          fontFamily: 'Menlo',
          fontFamilyFallback: const ['RobotoMono', 'monospace'],
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          height: 1.2,
        ),
      ),
    );
  }
}
