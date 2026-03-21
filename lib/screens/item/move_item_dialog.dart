import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/box.dart';
import '../../models/cabinet.dart';
import '../../models/item.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';
import '../../services/item_service.dart';

enum _LocationType { cabinet, box }

class MoveItemDialog extends StatefulWidget {
  final Item item;
  final VoidCallback? onMoved;

  const MoveItemDialog({
    super.key,
    required this.item,
    this.onMoved,
  });

  @override
  State<MoveItemDialog> createState() => _MoveItemDialogState();
}

class _MoveItemDialogState extends State<MoveItemDialog> {
  final _cabinetService = CabinetService();
  final _boxService = BoxService();
  final _itemService = ItemService();

  final _cabinetController = TextEditingController();
  final _boxController = TextEditingController();
  final _cabinetFocusNode = FocusNode();
  final _boxFocusNode = FocusNode();

  List<Cabinet> _cabinets = [];
  List<ItemBox> _boxes = [];
  bool _loading = true;
  bool _submitting = false;

  _LocationType _locationType = _LocationType.cabinet;
  String? _selectedCabinetId;
  String? _selectedBoxId;

  @override
  void initState() {
    super.initState();
    _selectedCabinetId = widget.item.cabinetId;
    _selectedBoxId = widget.item.boxId;
    // Default to whichever is currently set
    if (widget.item.boxId != null) {
      _locationType = _LocationType.box;
    }
    _loadData();
  }

  @override
  void dispose() {
    _cabinetController.dispose();
    _boxController.dispose();
    _cabinetFocusNode.dispose();
    _boxFocusNode.dispose();
    super.dispose();
  }

  String _cabinetDisplay(Cabinet c) =>
      '${containerAlphaCode(c.containerNumber)} ${c.title}';
  String _boxDisplay(ItemBox b) =>
      '${containerAlphaCode(b.containerNumber)} ${b.title}';

  Future<void> _loadData() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    try {
      final results = await Future.wait([
        _cabinetService.getCabinets(household.id),
        _boxService.getBoxes(household.id),
      ]);
      if (mounted) {
        setState(() {
          _cabinets = results[0] as List<Cabinet>;
          _boxes = results[1] as List<ItemBox>;
          _loading = false;
        });
        if (_selectedCabinetId != null) {
          final cab =
              _cabinets.where((c) => c.id == _selectedCabinetId).firstOrNull;
          if (cab != null) _cabinetController.text = _cabinetDisplay(cab);
        }
        if (_selectedBoxId != null) {
          final box =
              _boxes.where((b) => b.id == _selectedBoxId).firstOrNull;
          if (box != null) _boxController.text = _boxDisplay(box);
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _selectCabinet(Cabinet cabinet) {
    _cabinetController.text = _cabinetDisplay(cabinet);
    setState(() {
      _selectedCabinetId = cabinet.id;
      _selectedBoxId = null;
    });
  }

  void _clearCabinet() {
    _cabinetController.clear();
    setState(() => _selectedCabinetId = null);
  }

  void _selectBox(ItemBox box) {
    _boxController.text = _boxDisplay(box);
    setState(() {
      _selectedBoxId = box.id;
      _selectedCabinetId = null;
    });
  }

  void _clearBox() {
    _boxController.clear();
    setState(() => _selectedBoxId = null);
  }

  void _switchLocationType(_LocationType type) {
    setState(() {
      _locationType = type;
      if (type == _LocationType.cabinet) {
        _selectedBoxId = null;
        _boxController.clear();
      } else {
        _selectedCabinetId = null;
        _cabinetController.clear();
      }
    });
  }

  bool get _hasChanged =>
      _selectedCabinetId != widget.item.cabinetId ||
      _selectedBoxId != widget.item.boxId;

  Future<void> _submit() async {
    if (_locationType == _LocationType.cabinet && _cabinetController.text.isEmpty) {
      _selectedCabinetId = null;
    }
    if (_locationType == _LocationType.box && _boxController.text.isEmpty) {
      _selectedBoxId = null;
    }

    final l = AppLocalizations.of(context)!;
    setState(() => _submitting = true);
    try {
      await _itemService.updateItem(widget.item.id, {
        'cabinet_id': _selectedCabinetId,
        'box_id': _selectedBoxId,
      });
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.moveItemSuccess)),
        );
        widget.onMoved?.call();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l.moveItemFailed)),
        );
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(l.moveItemTitle)),
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
      content: _loading
          ? const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            )
          : SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Item name
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        widget.item.title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Toggle cabinet / box
                    SegmentedButton<_LocationType>(
                      segments: [
                        ButtonSegment(
                          value: _LocationType.cabinet,
                          label: Text(l.cabinetsTitle),
                          icon: const Icon(Icons.kitchen),
                        ),
                        ButtonSegment(
                          value: _LocationType.box,
                          label: Text(l.boxesTitle),
                          icon: const Icon(Icons.inventory_2),
                        ),
                      ],
                      selected: {_locationType},
                      onSelectionChanged: (s) => _switchLocationType(s.first),
                    ),
                    const SizedBox(height: 16),

                    // Picker for the active type
                    if (_locationType == _LocationType.cabinet)
                      RawAutocomplete<Cabinet>(
                        textEditingController: _cabinetController,
                        focusNode: _cabinetFocusNode,
                        displayStringForOption: _cabinetDisplay,
                        optionsBuilder: (textEditingValue) {
                          final q = textEditingValue.text.toUpperCase();
                          if (q.isEmpty) return _cabinets;
                          return _cabinets.where((c) =>
                              c.containerNumber.toUpperCase().contains(q) ||
                              c.title.toUpperCase().contains(q));
                        },
                        onSelected: _selectCabinet,
                        fieldViewBuilder:
                            (ctx, controller, focusNode, onSubmitted) {
                          return TextField(
                            controller: controller,
                            focusNode: focusNode,
                            decoration: InputDecoration(
                              labelText: l.cabinetOptionalLabel,
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.kitchen),
                              suffixIcon: _selectedCabinetId != null
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: _clearCabinet,
                                    )
                                  : null,
                            ),
                          );
                        },
                        optionsViewBuilder: (ctx, onSelected, options) {
                          return _OptionsDropdown<Cabinet>(
                            options: options,
                            onSelected: onSelected,
                            numberOf: (c) =>
                                containerAlphaCode(c.containerNumber),
                            titleOf: (c) => c.title,
                            theme: theme,
                          );
                        },
                      )
                    else
                      RawAutocomplete<ItemBox>(
                        textEditingController: _boxController,
                        focusNode: _boxFocusNode,
                        displayStringForOption: _boxDisplay,
                        optionsBuilder: (textEditingValue) {
                          final q = textEditingValue.text.toUpperCase();
                          if (q.isEmpty) return _boxes;
                          return _boxes.where((b) =>
                              b.containerNumber.toUpperCase().contains(q) ||
                              b.title.toUpperCase().contains(q));
                        },
                        onSelected: _selectBox,
                        fieldViewBuilder:
                            (ctx, controller, focusNode, onSubmitted) {
                          return TextField(
                            controller: controller,
                            focusNode: focusNode,
                            decoration: InputDecoration(
                              labelText: l.boxOptionalLabel,
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.inventory_2),
                              suffixIcon: _selectedBoxId != null
                                  ? IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: _clearBox,
                                    )
                                  : null,
                            ),
                          );
                        },
                        optionsViewBuilder: (ctx, onSelected, options) {
                          return _OptionsDropdown<ItemBox>(
                            options: options,
                            onSelected: onSelected,
                            numberOf: (b) =>
                                containerAlphaCode(b.containerNumber),
                            titleOf: (b) => b.title,
                            theme: theme,
                          );
                        },
                      ),
                    const SizedBox(height: 20),

                    // Move button
                    FilledButton.icon(
                      onPressed: _hasChanged && !_submitting ? _submit : null,
                      icon: _submitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.drive_file_move_outline),
                      label: Text(l.moveItem),
                    ),
                  ],
                ),
              ),
            ),
      actions: const [],
    );
  }
}

class _OptionsDropdown<T extends Object> extends StatelessWidget {
  final Iterable<T> options;
  final AutocompleteOnSelected<T> onSelected;
  final String Function(T) numberOf;
  final String Function(T) titleOf;
  final ThemeData theme;

  const _OptionsDropdown({
    required this.options,
    required this.onSelected,
    required this.numberOf,
    required this.titleOf,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: 200,
            maxWidth: MediaQuery.sizeOf(context).width - 32,
          ),
          child: ListView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: options.length,
            itemBuilder: (ctx, i) {
              final item = options.elementAt(i);
              return ListTile(
                leading: Text(
                  numberOf(item),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
                title: Text(titleOf(item)),
                onTap: () => onSelected(item),
              );
            },
          ),
        ),
      ),
    );
  }
}
