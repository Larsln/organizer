import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../models/cabinet.dart';
import '../../utils/id_format.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';
import '../../widgets/multi_category_picker.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_scan_sheet.dart';
import 'package:organizer/l10n/app_localizations.dart';

class BoxFormScreen extends StatefulWidget {
  final String? boxId;
  final String? cabinetId;
  final String? parentBoxId;

  const BoxFormScreen({
    super.key,
    this.boxId,
    this.cabinetId,
    this.parentBoxId,
  });

  bool get isEditing => boxId != null;

  @override
  State<BoxFormScreen> createState() => _BoxFormScreenState();
}

class _BoxFormScreenState extends State<BoxFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _boxService = BoxService();
  final _cabinetService = CabinetService();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _cabinetController = TextEditingController();
  final _parentBoxController = TextEditingController();
  final _cabinetFocusNode = FocusNode();
  final _parentBoxFocusNode = FocusNode();

  List<String> _selectedCategories = [];
  String? _selectedCabinetId;
  String? _selectedParentBoxId;
  bool _locationIsCabinet = true;
  List<Cabinet> _cabinets = [];
  List<ItemBox> _availableBoxes = [];
  bool _isLoading = false;
  bool _isLoadingData = true;

  @override
  void initState() {
    super.initState();
    _selectedCabinetId = widget.cabinetId;
    _selectedParentBoxId = widget.parentBoxId;
    if (widget.parentBoxId != null) _locationIsCabinet = false;
    _loadFormData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _cabinetController.dispose();
    _parentBoxController.dispose();
    _cabinetFocusNode.dispose();
    _parentBoxFocusNode.dispose();
    super.dispose();
  }

  String _cabinetDisplay(Cabinet c) => '${containerAlphaCode(c.containerNumber)} ${c.title}';
  String _boxDisplay(ItemBox b) => '${containerAlphaCode(b.containerNumber)} ${b.title}';

  Future<void> _loadFormData() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    try {
      final cabinets = await _cabinetService.getCabinets(household.id);
      final boxes = await _boxService.getBoxes(household.id);

      if (widget.isEditing) {
        final box = await _boxService.getBox(widget.boxId!);
        _titleController.text = box.title;
        _selectedCategories = List.from(box.categories);
        _descriptionController.text = box.description ?? '';
        _selectedCabinetId = box.cabinetId;
        _selectedParentBoxId = box.parentBoxId;
        if (box.parentBoxId != null) _locationIsCabinet = false;
      }

      if (mounted) {
        setState(() {
          _cabinets = cabinets;
          _availableBoxes = boxes.where((b) => b.id != widget.boxId).toList();
          _isLoadingData = false;
        });

        if (_selectedCabinetId != null) {
          final cab = _cabinets
              .where((c) => c.id == _selectedCabinetId)
              .firstOrNull;
          if (cab != null) _cabinetController.text = _cabinetDisplay(cab);
        }
        if (_selectedParentBoxId != null) {
          final box = _availableBoxes
              .where((b) => b.id == _selectedParentBoxId)
              .firstOrNull;
          if (box != null) _parentBoxController.text = _boxDisplay(box);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(AppLocalizations.of(context)!.failedToLoadFormData)),
        );
        context.pop();
      }
    }
  }

  void _selectCabinet(Cabinet cabinet) {
    _cabinetController.text = _cabinetDisplay(cabinet);
    _parentBoxController.clear();
    setState(() {
      _selectedCabinetId = cabinet.id;
      _selectedParentBoxId = null;
      _locationIsCabinet = true;
    });
  }

  void _clearCabinet() {
    _cabinetController.clear();
    setState(() => _selectedCabinetId = null);
  }

  void _selectParentBox(ItemBox box) {
    _parentBoxController.text = _boxDisplay(box);
    _cabinetController.clear();
    setState(() {
      _selectedParentBoxId = box.id;
      _selectedCabinetId = null;
      _locationIsCabinet = false;
    });
  }

  void _clearParentBox() {
    _parentBoxController.clear();
    setState(() => _selectedParentBoxId = null);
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

  Future<void> _scanForParentBox() async {
    final result = await showQrScanSheet(context);
    if (result == null || !mounted) return;
    final parsed = QrCodeData.tryParse(result);
    if (parsed != null && parsed.type == QrEntityType.box) {
      final match = _availableBoxes
          .where((b) =>
              b.containerNumber.toUpperCase() ==
              parsed.number.toUpperCase())
          .firstOrNull;
      if (match != null) {
        _selectParentBox(match);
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

  void _validateSelections() {
    if (_cabinetController.text.isEmpty) {
      _selectedCabinetId = null;
    } else if (_selectedCabinetId != null) {
      final cab =
          _cabinets.where((c) => c.id == _selectedCabinetId).firstOrNull;
      if (cab == null || _cabinetController.text != _cabinetDisplay(cab)) {
        _selectedCabinetId = null;
      }
    }
    if (_parentBoxController.text.isEmpty) {
      _selectedParentBoxId = null;
    } else if (_selectedParentBoxId != null) {
      final box = _availableBoxes
          .where((b) => b.id == _selectedParentBoxId)
          .firstOrNull;
      if (box == null || _parentBoxController.text != _boxDisplay(box)) {
        _selectedParentBoxId = null;
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _validateSelections();

    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() => _isLoading = true);

    try {
      if (widget.isEditing) {
        await _boxService.updateBox(
          widget.boxId!,
          title: _titleController.text.trim(),
          cabinetId: _selectedCabinetId,
          parentBoxId: _selectedParentBoxId,
          categories: _selectedCategories,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
        );
      } else {
        await _boxService.createBox(
          household.id,
          _titleController.text.trim(),
          cabinetId: _selectedCabinetId,
          parentBoxId: _selectedParentBoxId,
          categories: _selectedCategories,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
        );
      }

      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing
                ? AppLocalizations.of(context)!.failedToUpdateBox
                : AppLocalizations.of(context)!.failedToCreateBox),
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? l.editBox : l.newBox),
      ),
      body: _isLoadingData
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: l.titleLabel,
                        hintText: l.boxTitleHint,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.inventory_2),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return l.validationEnterTitle;
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    MultiCategoryPickerField(
                      selected: _selectedCategories,
                      onChanged: (val) =>
                          setState(() => _selectedCategories = val),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        labelText: l.descriptionLabel,
                        hintText: l.descriptionHint,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.description_outlined),
                      ),
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 16),

                    // ── Location toggle ─────────────────────────────
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(
                          value: true,
                          label: Text(l.cabinetsTitle),
                          icon: const Icon(Icons.kitchen),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text(l.boxesTitle),
                          icon: const Icon(Icons.inventory_2),
                        ),
                      ],
                      selected: {_locationIsCabinet},
                      onSelectionChanged: (s) {
                        setState(() {
                          _locationIsCabinet = s.first;
                          if (_locationIsCabinet) {
                            _selectedParentBoxId = null;
                            _parentBoxController.clear();
                          } else {
                            _selectedCabinetId = null;
                            _cabinetController.clear();
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // ── Location picker ─────────────────────────────
                    if (_locationIsCabinet)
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
                          return TextFormField(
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
                                    icon: const Icon(Icons.qr_code_scanner),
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
                            numberOf: (c) => containerAlphaCode(c.containerNumber),
                            titleOf: (c) => c.title,
                            theme: theme,
                          );
                        },
                      )
                    else
                      RawAutocomplete<ItemBox>(
                        textEditingController: _parentBoxController,
                        focusNode: _parentBoxFocusNode,
                        displayStringForOption: _boxDisplay,
                        optionsBuilder: (textEditingValue) {
                          final q = textEditingValue.text.toUpperCase();
                          if (q.isEmpty) return _availableBoxes;
                          return _availableBoxes.where((b) =>
                              b.containerNumber.toUpperCase().contains(q) ||
                              b.title.toUpperCase().contains(q));
                        },
                        onSelected: _selectParentBox,
                        fieldViewBuilder:
                            (ctx, controller, focusNode, onSubmitted) {
                          return TextFormField(
                            controller: controller,
                            focusNode: focusNode,
                            decoration: InputDecoration(
                              labelText: l.parentBoxOptionalLabel,
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.inventory_2),
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_selectedParentBoxId != null)
                                    IconButton(
                                      icon: const Icon(Icons.clear),
                                      onPressed: _clearParentBox,
                                    ),
                                  IconButton(
                                    icon: const Icon(Icons.qr_code_scanner),
                                    onPressed: _scanForParentBox,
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
                            numberOf: (b) => containerAlphaCode(b.containerNumber),
                            titleOf: (b) => b.title,
                            theme: theme,
                          );
                        },
                      ),
                    const SizedBox(height: 24),

                    FilledButton(
                      onPressed: _isLoading ? null : _save,
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(widget.isEditing
                              ? l.saveChanges
                              : l.createBox),
                    ),
                  ],
                ),
              ),
            ),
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
