import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/box.dart';
import '../models/cabinet.dart';
import '../models/item.dart';
import '../providers/household_provider.dart';

/// A breadcrumb segment with a label and optional navigation callback.
class BreadcrumbSegment {
  final String label;
  final VoidCallback? onTap;

  const BreadcrumbSegment({required this.label, this.onTap});
}

/// Shows the location hierarchy of an item or box.
///
/// Example: "Household > Cabinet Name > Box Name > Item"
///
/// Each tappable segment navigates to the parent entity.
class LocationBreadcrumb extends StatefulWidget {
  /// The item whose location hierarchy to display.
  final Item? item;

  /// The box whose location hierarchy to display.
  final ItemBox? box;

  /// Callback when a cabinet segment is tapped.
  final void Function(String cabinetId)? onCabinetTap;

  /// Callback when a box segment is tapped.
  final void Function(String boxId)? onBoxTap;

  /// Callback when the household segment is tapped.
  final VoidCallback? onHouseholdTap;

  const LocationBreadcrumb({
    super.key,
    this.item,
    this.box,
    this.onCabinetTap,
    this.onBoxTap,
    this.onHouseholdTap,
  }) : assert(item != null || box != null, 'Either item or box must be provided');

  @override
  State<LocationBreadcrumb> createState() => _LocationBreadcrumbState();
}

class _LocationBreadcrumbState extends State<LocationBreadcrumb> {
  List<BreadcrumbSegment> _segments = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _buildBreadcrumb();
  }

  @override
  void didUpdateWidget(LocationBreadcrumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item?.id != widget.item?.id ||
        oldWidget.box?.id != widget.box?.id) {
      _buildBreadcrumb();
    }
  }

  Future<void> _buildBreadcrumb() async {
    setState(() => _isLoading = true);

    final segments = <BreadcrumbSegment>[];
    final supabase = Supabase.instance.client;
    final householdProvider =
        Provider.of<HouseholdProvider>(context, listen: false);
    final household = householdProvider.currentHousehold;

    // Household segment
    if (household != null) {
      segments.add(BreadcrumbSegment(
        label: household.name,
        onTap: widget.onHouseholdTap,
      ));
    }

    try {
      if (widget.item != null) {
        final item = widget.item!;

        // Resolve cabinet
        if (item.cabinetId != null) {
          final cabinetRows = await supabase
              .from('cabinets')
              .select()
              .eq('id', item.cabinetId!)
              .limit(1);
          if ((cabinetRows as List).isNotEmpty) {
            final cabinet = Cabinet.fromJson(cabinetRows.first);
            segments.add(BreadcrumbSegment(
              label: cabinet.title,
              onTap: widget.onCabinetTap != null
                  ? () => widget.onCabinetTap!(cabinet.id)
                  : null,
            ));
          }
        }

        // Resolve box
        if (item.boxId != null) {
          final boxRows = await supabase
              .from('boxes')
              .select()
              .eq('id', item.boxId!)
              .limit(1);
          if ((boxRows as List).isNotEmpty) {
            final box = ItemBox.fromJson(boxRows.first);
            segments.add(BreadcrumbSegment(
              label: box.title,
              onTap: widget.onBoxTap != null
                  ? () => widget.onBoxTap!(box.id)
                  : null,
            ));
          }
        }

        // Current item
        segments.add(BreadcrumbSegment(label: item.title));
      } else if (widget.box != null) {
        final box = widget.box!;

        // Resolve cabinet
        if (box.cabinetId != null) {
          final cabinetRows = await supabase
              .from('cabinets')
              .select()
              .eq('id', box.cabinetId!)
              .limit(1);
          if ((cabinetRows as List).isNotEmpty) {
            final cabinet = Cabinet.fromJson(cabinetRows.first);
            segments.add(BreadcrumbSegment(
              label: cabinet.title,
              onTap: widget.onCabinetTap != null
                  ? () => widget.onCabinetTap!(cabinet.id)
                  : null,
            ));
          }
        }

        // Resolve parent box
        if (box.parentBoxId != null) {
          final parentRows = await supabase
              .from('boxes')
              .select()
              .eq('id', box.parentBoxId!)
              .limit(1);
          if ((parentRows as List).isNotEmpty) {
            final parentBox = ItemBox.fromJson(parentRows.first);
            segments.add(BreadcrumbSegment(
              label: parentBox.title,
              onTap: widget.onBoxTap != null
                  ? () => widget.onBoxTap!(parentBox.id)
                  : null,
            ));
          }
        }

        // Current box
        segments.add(BreadcrumbSegment(label: box.title));
      }
    } catch (_) {
      // If resolution fails, show what we have
    }

    if (mounted) {
      setState(() {
        _segments = segments;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }

    if (_segments.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < _segments.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            _buildSegment(context, _segments[i], isLast: i == _segments.length - 1),
          ],
        ],
      ),
    );
  }

  Widget _buildSegment(
    BuildContext context,
    BreadcrumbSegment segment, {
    required bool isLast,
  }) {
    final textStyle = Theme.of(context).textTheme.bodySmall?.copyWith(
          color: isLast
              ? Theme.of(context).colorScheme.onSurface
              : Theme.of(context).colorScheme.primary,
          fontWeight: isLast ? FontWeight.w600 : FontWeight.normal,
        );

    if (segment.onTap != null && !isLast) {
      return InkWell(
        onTap: segment.onTap,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: Text(segment.label, style: textStyle),
        ),
      );
    }

    return Text(segment.label, style: textStyle);
  }
}
