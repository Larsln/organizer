import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/box.dart';
import '../../utils/id_format.dart';
import '../../models/cabinet.dart';
import '../../providers/category_tag_provider.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';
import '../../services/category_tag_service.dart';
import '../../services/item_service.dart';
import '../../widgets/photo_gallery.dart';
import '../../widgets/qr_code_widget.dart';
import '../../widgets/qr_scan_sheet.dart';
import 'package:organizer/l10n/app_localizations.dart';


class ItemFormScreen extends StatefulWidget {
  final String? itemId;
  final String? cabinetId;
  final String? boxId;

  const ItemFormScreen({
    super.key,
    this.itemId,
    this.cabinetId,
    this.boxId,
  });

  bool get isEditing => itemId != null;

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _itemService = ItemService();
  final _cabinetService = CabinetService();
  final _boxService = BoxService();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _cabinetController = TextEditingController();
  final _boxController = TextEditingController();
  final _cabinetFocusNode = FocusNode();
  final _boxFocusNode = FocusNode();

  List<String> _selectedCategories = [];
  String? _externalBarcode;
  String? _selectedCabinetId;
  String? _selectedBoxId;
  bool _locationIsCabinet = true;
  List<Cabinet> _cabinets = [];
  List<ItemBox> _boxes = [];
  bool _isLoading = false;
  bool _isLoadingData = true;

  // Pending photos for create mode
  final List<XFile> _pendingPhotos = [];
  bool _isUploadingPhotos = false;

  @override
  void initState() {
    super.initState();
    _selectedCabinetId = widget.cabinetId;
    _selectedBoxId = widget.boxId;
    if (widget.boxId != null) _locationIsCabinet = false;
    _loadFormData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _quantityController.dispose();
    _cabinetController.dispose();
    _boxController.dispose();
    _cabinetFocusNode.dispose();
    _boxFocusNode.dispose();
    super.dispose();
  }

  String _cabinetDisplay(Cabinet c) => '${containerAlphaCode(c.containerNumber)} ${c.title}';
  String _boxDisplay(ItemBox b) => '${containerAlphaCode(b.containerNumber)} ${b.title}';

  void _selectCabinet(Cabinet cabinet) {
    _cabinetController.text = _cabinetDisplay(cabinet);
    _boxController.clear();
    setState(() {
      _selectedCabinetId = cabinet.id;
      _selectedBoxId = null;
      _locationIsCabinet = true;
    });
  }

  void _clearCabinet() {
    _cabinetController.clear();
    setState(() => _selectedCabinetId = null);
  }

  void _selectBox(ItemBox box) {
    _boxController.text = _boxDisplay(box);
    _cabinetController.clear();
    setState(() {
      _selectedBoxId = box.id;
      _selectedCabinetId = null;
      _locationIsCabinet = false;
    });
  }

  void _clearBox() {
    _boxController.clear();
    setState(() => _selectedBoxId = null);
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
    if (_boxController.text.isEmpty) {
      _selectedBoxId = null;
    } else if (_selectedBoxId != null) {
      final box =
          _boxes.where((b) => b.id == _selectedBoxId).firstOrNull;
      if (box == null || _boxController.text != _boxDisplay(box)) {
        _selectedBoxId = null;
      }
    }
  }

  Future<void> _loadFormData() async {
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    try {
      final cabinets = await _cabinetService.getCabinets(household.id);
      final boxes = await _boxService.getBoxes(household.id);

      if (widget.isEditing) {
        final item = await _itemService.getItem(widget.itemId!);
        _titleController.text = item.title;
        _descriptionController.text = item.description ?? '';
        _selectedCategories = List.from(item.tags);
        _quantityController.text = item.quantity.toString();
        _externalBarcode = item.externalBarcode;
        _selectedCabinetId = item.cabinetId;
        _selectedBoxId = item.boxId;
        if (item.boxId != null) _locationIsCabinet = false;
      }

      if (mounted) {
        setState(() {
          _cabinets = cabinets;
          _boxes = boxes;
          _isLoadingData = false;
        });

        if (_selectedCabinetId != null) {
          final cab = _cabinets
              .where((c) => c.id == _selectedCabinetId)
              .firstOrNull;
          if (cab != null) _cabinetController.text = _cabinetDisplay(cab);
        }
        if (_selectedBoxId != null) {
          final box = _boxes
              .where((b) => b.id == _selectedBoxId)
              .firstOrNull;
          if (box != null) _boxController.text = _boxDisplay(box);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(AppLocalizations.of(context)!.failedToLoadItemDetails)),
        );
        context.pop();
      }
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: source,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );
    if (file != null && mounted) {
      setState(() => _pendingPhotos.add(file));
    }
  }

  Future<void> _uploadPendingPhotos(
      String itemId, String householdId) async {
    for (final file in _pendingPhotos) {
      final fileExt = file.path.split('.').last.toLowerCase();
      final fileName = '${const Uuid().v4()}.$fileExt';
      final bytes = await File(file.path).readAsBytes();
      final storagePath = await _itemService.uploadPhoto(
        householdId: householdId,
        itemId: itemId,
        fileName: fileName,
        fileBytes: bytes,
      );
      await _itemService.addItemPhoto(itemId, storagePath, fileName);
    }
  }

  Future<void> _scanBarcode() async {
    final result = await showQrScanSheet(context);
    if (result != null) {
      setState(() => _externalBarcode = result);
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
        final fields = <String, dynamic>{
          'title': _titleController.text.trim(),
          'description': _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          'tags': _selectedCategories,
          'quantity': int.tryParse(_quantityController.text.trim()) ?? 1,
          'cabinet_id': _selectedCabinetId,
          'box_id': _selectedBoxId,
          'external_barcode': _externalBarcode,
        };
        await _itemService.updateItem(widget.itemId!, fields);
      } else {
        final item = await _itemService.createItem(
          household.id,
          _titleController.text.trim(),
          boxId: _selectedBoxId,
          cabinetId: _selectedCabinetId,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          tags: _selectedCategories.isEmpty ? null : _selectedCategories,
          quantity: int.tryParse(_quantityController.text.trim()) ?? 1,
          externalBarcode: _externalBarcode,
        );

        // Upload photos separately — don't let upload failure hide a successful create
        if (_pendingPhotos.isNotEmpty) {
          setState(() => _isUploadingPhotos = true);
          try {
            await _uploadPendingPhotos(item.id, household.id);
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Fotos konnten nicht hochgeladen werden.'),
                ),
              );
            }
          }
        }

        if (mounted) {
          context.pop();
        }
        return;
      }

      // Edit path
      if (mounted) {
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing
                ? AppLocalizations.of(context)!.failedToUpdateItem
                : AppLocalizations.of(context)!.failedToCreateItem),
          ),
        );
        setState(() {
          _isLoading = false;
          _isUploadingPhotos = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    final customCategories = context
        .watch<CategoryTagProvider>()
        .categories
        .map((c) => c.name)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? l.editItem : l.newItem),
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
                    // ── Photos ──────────────────────────────────────────────
                    if (widget.isEditing) ...[
                      PhotoGallery(
                        itemId: widget.itemId!,
                        householdId: household?.id ?? '',
                      ),
                      const SizedBox(height: 16),
                    ] else ...[
                      _PendingPhotoSection(
                        photos: _pendingPhotos,
                        onPickPhoto: _pickPhoto,
                        onRemove: (i) =>
                            setState(() => _pendingPhotos.removeAt(i)),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // ── Title ───────────────────────────────────────────────
                    TextFormField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: l.titleLabel,
                        hintText: l.itemTitleHint,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.label_outline),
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

                    // ── Categories (multi-select) ────────────────────────────
                    _CategoryPickerField(
                      selected: _selectedCategories,
                      householdId: household?.id ?? '',
                      customCategories: customCategories,
                      onChanged: (val) =>
                          setState(() => _selectedCategories = val),
                    ),
                    const SizedBox(height: 16),

                    // ── Description ─────────────────────────────────────────
                    TextFormField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        labelText: l.descriptionLabel,
                        hintText: l.notesHint,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.description_outlined),
                      ),
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 16),

                    // ── Quantity ─────────────────────────────────────────────
                    TextFormField(
                      controller: _quantityController,
                      decoration: InputDecoration(
                        labelText: l.quantityLabel,
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.numbers),
                      ),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (value) {
                        if (value != null && value.isNotEmpty) {
                          final qty = int.tryParse(value);
                          if (qty == null || qty < 1) {
                            return l.validationQuantityMin;
                          }
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // ── External barcode ─────────────────────────────────────
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: theme.colorScheme.outline),
                      ),
                      leading: const Icon(Icons.barcode_reader),
                      title: Text(
                        _externalBarcode ?? l.scanProductCode,
                        style: _externalBarcode == null
                            ? TextStyle(color: theme.hintColor)
                            : null,
                      ),
                      subtitle: _externalBarcode != null
                          ? Text(l.productBarcode)
                          : null,
                      trailing: _externalBarcode != null
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () =>
                                  setState(() => _externalBarcode = null),
                            )
                          : const Icon(Icons.chevron_right),
                      onTap: _scanBarcode,
                    ),
                    const SizedBox(height: 16),

                    // ── Location toggle ─────────────────────────────────────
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
                            _selectedBoxId = null;
                            _boxController.clear();
                          } else {
                            _selectedCabinetId = null;
                            _cabinetController.clear();
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // ── Location picker ─────────────────────────────────────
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
                          return TextFormField(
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
                                    icon: const Icon(Icons.qr_code_scanner),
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
                            numberOf: (b) => containerAlphaCode(b.containerNumber),
                            titleOf: (b) => b.title,
                            theme: theme,
                          );
                        },
                      ),
                    const SizedBox(height: 24),

                    // ── Save button ──────────────────────────────────────────
                    FilledButton(
                      onPressed: _isLoading ? null : _save,
                      child: _isLoading
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white),
                                ),
                                const SizedBox(width: 10),
                                Text(_isUploadingPhotos
                                    ? 'Fotos werden hochgeladen…'
                                    : 'Speichern…'),
                              ],
                            )
                          : Text(widget.isEditing ? l.saveChanges : l.createItem),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
    );
  }
}

// ── Pending photo section (create mode) ──────────────────────────────────────

class _PendingPhotoSection extends StatelessWidget {
  final List<XFile> photos;
  final void Function(ImageSource) onPickPhoto;
  final void Function(int) onRemove;

  const _PendingPhotoSection({
    required this.photos,
    required this.onPickPhoto,
    required this.onRemove,
  });

  void _showPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Foto aufnehmen'),
              onTap: () {
                Navigator.of(ctx).pop();
                onPickPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Aus Galerie wählen'),
              onTap: () {
                Navigator.of(ctx).pop();
                onPickPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 120,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          // Add button
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              onTap: () => _showPicker(context),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_a_photo,
                        color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(height: 4),
                    Text('Foto hinzufügen',
                        style: theme.textTheme.labelSmall,
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ),

          // Pending photo thumbnails
          for (int i = 0; i < photos.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      File(photos[i].path),
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => onRemove(i),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close,
                            size: 14, color: Colors.white),
                      ),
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

// ── Category picker ──────────────────────────────────────────────────────────

class _CategoryPickerField extends StatelessWidget {
  final List<String> selected;
  final String householdId;
  final List<String> customCategories;
  final ValueChanged<List<String>> onChanged;

  const _CategoryPickerField({
    required this.selected,
    required this.householdId,
    required this.customCategories,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final provider =
          Provider.of<CategoryTagProvider>(context, listen: false);
      final result = await showModalBottomSheet<List<String>>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _CategoryPickerSheet(
            selected: selected,
            householdId: householdId,
            customCategories: customCategories,
            onReload: () => provider.load(householdId),
          ),
        );
        if (result != null) {
          onChanged(result);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(color: theme.colorScheme.outline),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(Icons.category_outlined,
                color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: selected.isEmpty
                  ? Text(
                      l.noCategoryOption,
                      style: theme.textTheme.bodyLarge
                          ?.copyWith(color: theme.hintColor),
                    )
                  : Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: selected
                          .map((c) => Chip(
                                label: Text(c),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                              ))
                          .toList(),
                    ),
            ),
            Icon(Icons.chevron_right,
                color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _CategoryPickerSheet extends StatefulWidget {
  final List<String> selected;
  final String householdId;
  final List<String> customCategories;
  final VoidCallback onReload;

  const _CategoryPickerSheet({
    required this.selected,
    required this.householdId,
    required this.customCategories,
    required this.onReload,
  });

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  final _service = CategoryTagService();
  final _controller = TextEditingController();
  late List<String> _selected;
  late List<String> _allCategories;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.selected);
    _allCategories = List.from(widget.customCategories)..sort();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle(String cat) {
    setState(() {
      if (_selected.contains(cat)) {
        _selected.remove(cat);
      } else {
        _selected.add(cat);
      }
    });
  }

  Future<void> _deleteCategory(String cat) async {
    final l = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteCategoryTitle),
        content: Text(l.deleteCategoryConfirm(cat)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deleteCategoryByName(widget.householdId, cat);
      widget.onReload();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _allCategories.remove(cat);
        _selected.remove(cat);
      });
    }
  }

  Future<void> _addCustom() async {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    setState(() => _adding = true);
    try {
      await _service.createCategory(widget.householdId, name);
      widget.onReload();
    } catch (_) {}
    if (mounted) {
      setState(() {
        if (!_allCategories.contains(name)) {
          _allCategories.add(name);
          _allCategories.sort();
        }
        if (!_selected.contains(name)) _selected.add(name);
        _controller.clear();
        _adding = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (ctx, scroll) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(l.categoryLabel, style: theme.textTheme.titleMedium),
                const Spacer(),
                if (_selected.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _selected.clear()),
                    child: Text(l.noCategoryOption),
                  ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(_selected),
                  child: const Text('OK'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _allCategories.map((cat) {
                    return FilterChip(
                      label: Text(cat),
                      selected: _selected.contains(cat),
                      onSelected: (_) => _toggle(cat),
                      onDeleted: () => _deleteCategory(cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        decoration: InputDecoration(
                          hintText: l.newCategoryHint,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        textCapitalization: TextCapitalization.words,
                        onSubmitted: (_) => _addCustom(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _adding ? null : _addCustom,
                      child: _adding
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Autocomplete options dropdown ─────────────────────────────────────────────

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

