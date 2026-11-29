import 'package:flutter/material.dart';

/// The Organizer logo tile shown on the sign-in and sign-up screens.
class BrandMark extends StatelessWidget {
  final double size;

  const BrandMark({super.key, this.size = 76});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: scheme.primary,
          borderRadius: BorderRadius.circular(size * 0.29),
          boxShadow: [
            BoxShadow(
              color: scheme.primary.withValues(alpha: 0.28),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Icon(
          Icons.inventory_2_rounded,
          size: size * 0.5,
          color: scheme.onPrimary,
        ),
      ),
    );
  }
}
