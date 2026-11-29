import 'package:flutter/material.dart';

/// One thing that can be added from a plus button.
class AddMenuEntry {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const AddMenuEntry({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

/// A plus button whose choices open as a small menu right at the button,
/// instead of a sheet that covers the lower part of the screen.
class AddMenu extends StatelessWidget {
  final List<AddMenuEntry> entries;

  /// Builds the button; call `toggle` from its tap handler.
  final Widget Function(BuildContext context, VoidCallback toggle) builder;

  const AddMenu({super.key, required this.entries, required this.builder});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MenuAnchor(
      alignmentOffset: const Offset(0, 8),
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 8),
        ),
      ),
      menuChildren: [
        for (final entry in entries)
          MenuItemButton(
            leadingIcon: Icon(entry.icon),
            onPressed: entry.onTap,
            style: MenuItemButton.styleFrom(
              minimumSize: const Size(220, 52),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              textStyle: theme.textTheme.bodyLarge,
            ),
            child: Text(entry.label),
          ),
      ],
      builder: (context, controller, _) => builder(
        context,
        () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// The square plus used in the bottom bars.
class AddSquareButton extends StatelessWidget {
  final List<AddMenuEntry> entries;
  final String tooltip;
  final double size;

  const AddSquareButton({
    super.key,
    required this.entries,
    required this.tooltip,
    this.size = 54,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AddMenu(
      entries: entries,
      builder: (context, toggle) => SizedBox(
        width: size,
        height: size,
        child: IconButton.outlined(
          key: const Key('add-button'),
          onPressed: toggle,
          tooltip: tooltip,
          style: IconButton.styleFrom(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            side: BorderSide(color: scheme.outlineVariant),
            backgroundColor: scheme.surfaceContainerLow,
          ),
          icon: const Icon(Icons.add),
        ),
      ),
    );
  }
}
