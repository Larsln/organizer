import 'dart:math' as math;
import 'package:flutter/material.dart';

class ExpandableFabAction {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  const ExpandableFabAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
  });
}

class ExpandableFab extends StatefulWidget {
  final List<ExpandableFabAction> actions;

  const ExpandableFab({super.key, required this.actions});

  @override
  State<ExpandableFab> createState() => _ExpandableFabState();
}

class _ExpandableFabState extends State<ExpandableFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _expandAnimation;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _expandAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _isOpen = !_isOpen;
      if (_isOpen) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    });
  }

  void _close() {
    if (_isOpen) _toggle();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The outer SizedBox.expand makes this widget fill the entire
    // floatingActionButton area (which Flutter lays out over the full
    // Scaffold body). The Stack puts a tap-catching scrim below the
    // actual buttons so taps outside close the menu.
    return SizedBox.expand(
      child: Stack(
        children: [
          // Fullscreen scrim – only active when open
          if (_isOpen)
            Positioned.fill(
              child: GestureDetector(
                onTap: _close,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox.expand(),
              ),
            ),
          // FAB column in the bottom-right
          Positioned(
            right: 16,
            bottom: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                IgnorePointer(
                  ignoring: !_isOpen,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(widget.actions.length, (i) {
                      final action = widget.actions[i];
                      final onAction = ThemeData.estimateBrightnessForColor(
                                  action.color) ==
                              Brightness.dark
                          ? Colors.white
                          : const Color(0xFF1C1B19);
                      return FadeTransition(
                        opacity: _expandAnimation,
                        child: SizeTransition(
                          sizeFactor: _expandAnimation,
                          axisAlignment: -1.0,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Material(
                                elevation: 4,
                                shadowColor:
                                    action.color.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(14),
                                color: action.color,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    _close();
                                    action.onPressed();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 10),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(action.icon,
                                            size: 20, color: onAction),
                                        const SizedBox(width: 10),
                                        Text(
                                          action.label,
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(
                                            color: onAction,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                const SizedBox(height: 4),
                FloatingActionButton(
                  onPressed: _toggle,
                  child: AnimatedBuilder(
                    animation: _expandAnimation,
                    builder: (context, child) {
                      return Transform.rotate(
                        angle: _expandAnimation.value * math.pi / 4,
                        child: const Icon(Icons.add),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
