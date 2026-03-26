import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/box.dart';
import '../../models/cabinet.dart';
import '../../models/item.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';
import '../../services/item_location_service.dart';
import '../../services/removal_service.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_scan_sheet.dart';

enum _LocationType { cabinet, box }

class MoveItemDialog extends StatefulWidget {
  final Item item;
  final int? initialQuantity;
  final int? maxQuantity;
  final VoidCallback? onMoved;

  const MoveItemDialog({
    super.key,
    required this.item,
    this.initialQuantity,
    this.maxQuantity,
    this.onMoved,
  });

  @override
  State<MoveItemDialog> createState() => _MoveItemDialogState();
}

class _MoveItemDialogState extends State<MoveItemDialog> {
  final _cabinetService = CabinetService();
  final _boxService = BoxService();
  final _removalService = RemovalService();
  final _locationService = ItemLocationService();

  final _cabinetController = TextEditingController();
  final _boxController = TextEditingController();
  final _quantityController = TextEditingController();
  final _cabinetFocusNode = FocusNode();
  final _boxFocusNode = FocusNode();

  List<Cabinet> _cabinets = [];
  List<ItemBox> _boxes = [];
  bool _loading = true;
  bool _submitting = false;

  _LocationType _locationType = _LocationType.cabinet;
  String? _selectedCabinetId;
  String? _selectedBoxId;

  late int _quantity;
  int _availableQuantity = 1;
  bool _loadingAvailable = true;

  @override
  void initState() {
    super.initState();
    _selectedCabinetId = widget.item.cabinetId;
    _selectedBoxId = widget.item.boxId;
    if (widget.item.boxId != null) {
      _locationType = _LocationType.box;
    }
    _quantity = widget.initialQuantity ?? widget.item.quantity;
    _quantityController.text = _quantity.toString();
    _loadData();
  }

  @override
  void dispose() {
    _cabinetController.dispose();
    _boxController.dispose();
    _quantityController.dispose();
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
        if (widget.maxQuantity == null)
          _removalService.getQuantityOut(widget.item.id),
      ]);
      if (mounted) {
        setState(() {
          _cabinets = results[0] as List<Cabinet>;
          _boxes = results[1] as List<ItemBox>;
          _loading = false;

          if (widget.maxQuantity != null) {
            _availableQuantity = widget.maxQuantity!;
          } else {
            final out = results[2] as int;
            _availableQuantity =
                (widget.item.quantity - out).clamp(0, widget.item.quantity);
          }
          _quantity = _quantity.clamp(1, _availableQuantity);
          _quantityController.text = _quantity.toString();
          _loadingAvailable = false;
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
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingAvailable = false;
        });
      }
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

  void _adjustQuantity(int delta) {
    final newVal = (_quantity + delta).clamp(1, _availableQuantity);
    setState(() {
      _quantity = newVal;
      _quantityController.text = newVal.toString();
    });
  }

  void _onQuantityChanged(String value) {
    final parsed = int.tryParse(value);
    if (parsed != null) {
      setState(() {
        _quantity = parsed.clamp(1, _availableQuantity);
      });
    }
  }

  Future<void> _scanForCabinet() async {
    final result = await showQrScanSheet(context);
    if (result == null || !mounted) return;
    final parsed = QrCodeData.tryParse(result);
    if (parsed != null && parsed.type == QrEntityType.cabinet) {
      final match = _cabinets
          .where((c) =>
              c.containerNumber.toUpperCase() ==
              parsed.number.toUpperCase())
          .firstOrNull;
      if (match != null) {
        _selectCabinet(match);
        return;
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context)!.entityNotFound)),
      );
    }
  }

  Future<void> _scanForBox() async {
    final result = await showQrScanSheet(context);
    if (result == null || !mounted) return;
    final parsed = QrCodeData.tryParse(result);
    if (parsed != null && parsed.type == QrEntityType.box) {
      final match = _boxes
          .where((b) =>
              b.containerNumber.toUpperCase() ==
              parsed.number.toUpperCase())
          .firstOrNull;
      if (match != null) {
        _selectBox(match);
        return;
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context)!.entityNotFound)),
      );
    }
  }

  bool get _hasChanged =>
      _selectedCabinetId != widget.item.cabinetId ||
      _selectedBoxId != widget.item.boxId;

  Future<void> _submit() async {
    if (_locationType == _LocationType.cabinet &&
        _cabinetController.text.isEmpty) {
      _selectedCabinetId = null;
    }
    if (_locationType == _LocationType.box && _boxController.text.isEmpty) {
      _selectedBoxId = null;
    }

    final l = AppLocalizations.of(context)!;
    setState(() => _submitting = true);
    try {
      if (_quantity >= widget.item.quantity) {
        // Move all: collapse split, recreate single entry at destination
        // (DB triggers sync items.cabinet_id/box_id and items.quantity)
        await _locationService.deleteAllForItem(widget.item.id);
        await _locationService.addLocation(
          itemId: widget.item.id,
          cabinetId: _selectedCabinetId,
          boxId: _selectedBoxId,
          quantity: _quantity,
        );
      } else {
        // Partial move: distribute via item_locations (keeps same ID)
        await _locationService.movePartial(
          widget.item,
          _quantity,
          toCabinetId: _selectedCabinetId,
          toBoxId: _selectedBoxId,
        );
      }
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
    final showQuantity = widget.item.quantity > 1;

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

                    // Quantity stepper (only if item has more than 1)
                    if (showQuantity) ...[
                      if (_loadingAvailable)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: LinearProgressIndicator(),
                        )
                      else ...[
                        Text(
                          l.quantityAvailable(_availableQuantity),
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            IconButton.outlined(
                              onPressed: _quantity > 1
                                  ? () => _adjustQuantity(-1)
                                  : null,
                              icon: const Icon(Icons.remove),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _quantityController,
                                textAlign: TextAlign.center,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ],
                                onChanged: _onQuantityChanged,
                                decoration: const InputDecoration(
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 12),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              onPressed: _quantity < _availableQuantity
                                  ? () => _adjustQuantity(1)
                                  : null,
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],
                    ],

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
                      onSelectionChanged: (s) =>
                          _switchLocationType(s.first),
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
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_selectedCabinetId != null)
                                    IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: _clearCabinet,
                                    ),
                                  IconButton(
                                    icon:
                                        const Icon(Icons.qr_code_scanner),
                                    onPressed: _scanForCabinet,
                                  ),
                                ],
                              ),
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
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_selectedBoxId != null)
                                    IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: _clearBox,
                                    ),
                                  IconButton(
                                    icon:
                                        const Icon(Icons.qr_code_scanner),
                                    onPressed: _scanForBox,
                                  ),
                                ],
                              ),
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
                      onPressed:
                          _hasChanged && !_submitting && !_loadingAvailable
                              ? _submit
                              : null,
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
