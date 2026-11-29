import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:organizer/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/item.dart';
import '../models/item_field.dart';
import '../providers/category_tag_provider.dart';
import '../services/field_service.dart';
import '../services/item_service.dart';
import '../utils/id_format.dart';
import 'code_badge.dart';
import 'entity_actions.dart';
import 'move_sheet.dart';
import 'qr_scan_sheet.dart';

/// Creates items, one after the other.
///
/// The name is the only thing that has to be typed. Everything else is one
/// tap on a chip below it: number, photo, category, best-before date, note,
/// product code and place. A chip that is set shows its value, so the row of
/// chips is also the summary of what will be saved. After "add" the sheet
/// stays open for the next item; category and place carry over, because
/// things that are put away together usually share them.
class QuickAddSheet extends StatefulWidget {
  final String householdId;

  /// Where the items go; all null lets the person choose in the sheet.
  final String? placeName;
  final String? boxId;
  final String? cabinetId;

  const QuickAddSheet({
    super.key,
    required this.householdId,
    this.placeName,
    this.boxId,
    this.cabinetId,
  });

  /// Returns true if at least one item was added.
  static Future<bool> show(
    BuildContext context, {
    required String householdId,
    String? placeName,
    String? boxId,
    String? cabinetId,
  }) async {
    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => QuickAddSheet(
        householdId: householdId,
        placeName: placeName,
        boxId: boxId,
        cabinetId: cabinetId,
      ),
    );
    return added ?? false;
  }

  @override
  State<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends State<QuickAddSheet> {
  final _items = ItemService();
  final _fields = FieldService();
  final _picker = ImagePicker();
  final _titleController = TextEditingController();
  final _noteController = TextEditingController();
  final _titleFocus = FocusNode();

  final List<Item> _added = [];
  bool _saving = false;
  bool _failed = false;

  // What the next item gets.
  int _quantity = 1;
  final List<XFile> _photos = [];
  String? _category;
  DateTime? _bestBefore;
  bool _showNote = false;
  String? _barcode;
  bool _choosingCategory = false;

  // Where it goes.
  late String? _placeName = widget.placeName;
  late String? _boxId = widget.boxId;
  late String? _cabinetId = widget.cabinetId;

  @override
  void initState() {
    super.initState();
    final categories = context.read<CategoryTagProvider>();
    if (!categories.loaded) categories.load(widget.householdId);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    try {
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (photo != null && mounted) setState(() => _photos.add(photo));
    } on PlatformException {
      // No camera or no permission: the item can still be added.
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _bestBefore ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 30),
    );
    if (picked != null && mounted) setState(() => _bestBefore = picked);
  }

  Future<void> _scanBarcode() async {
    final code = await showQrScanSheet(context);
    if (code != null && code.isNotEmpty && mounted) {
      setState(() => _barcode = code);
    }
  }

  Future<void> _choosePlace() async {
    final l = AppLocalizations.of(context)!;
    final title = _titleController.text.trim();
    final target = await showMoveSheet(
      context,
      subject: title.isEmpty ? l.itemFallbackTitle : title,
      currentCabinetId: _cabinetId,
      currentBoxId: _boxId,
    );
    if (target == null || !mounted) return;
    setState(() {
      _cabinetId = target.cabinetId;
      _boxId = target.boxId;
      _placeName = target.isLoose ? null : target.label;
    });
  }

  Future<void> _saveBestBefore(String itemId, DateTime date) async {
    final l = AppLocalizations.of(context)!;
    final definitions = await _fields.getDefinitions(widget.householdId);
    final field = definitions.where((d) => d.isExpiry).firstOrNull ??
        await _fields.createDefinition(
          householdId: widget.householdId,
          name: l.fieldPresetExpiry,
          kind: FieldKind.date,
          role: FieldDefinition.roleExpiry,
        );
    await _fields.setValue(
      itemId,
      field.id,
      ItemFieldValue.columnsFor(FieldKind.date, date)!,
    );
  }

  Future<void> _add() async {
    final title = _titleController.text.trim();
    if (title.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      final item = await _items.createItem(
        widget.householdId,
        title,
        boxId: _boxId,
        cabinetId: _cabinetId,
        quantity: _quantity,
        description: _showNote ? _noteController.text.trim() : '',
        categoryNames: [?_category],
        externalBarcode: _barcode,
      );

      // The item exists; a failed extra must not make it look unsaved.
      var extrasFailed = false;
      for (final photo in _photos) {
        try {
          final extension = photo.path.split('.').last.toLowerCase();
          final fileName = '${const Uuid().v4()}.$extension';
          final path = await _items.uploadPhoto(
            householdId: widget.householdId,
            itemId: item.id,
            fileName: fileName,
            fileBytes: await File(photo.path).readAsBytes(),
          );
          await _items.addItemPhoto(item.id, path, fileName);
        } catch (_) {
          extrasFailed = true;
        }
      }
      if (_bestBefore != null) {
        try {
          await _saveBestBefore(item.id, _bestBefore!);
        } catch (_) {
          extrasFailed = true;
        }
      }

      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {
        _added.insert(0, item);
        _titleController.clear();
        _noteController.clear();
        _quantity = 1;
        _photos.clear();
        _bestBefore = null;
        _showNote = false;
        _barcode = null;
        _choosingCategory = false;
        _saving = false;
        _failed = extrasFailed;
      });
      _titleFocus.requestFocus();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  void _close() => Navigator.of(context).pop(_added.isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final categories =
        context.watch<CategoryTagProvider>().categories.map((c) => c.name);
    final canAdd = _titleController.text.trim().isNotEmpty && !_saving;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _placeName == null
                            ? l.quickAddTitleNoPlace
                            : l.quickAddTitle(_placeName!),
                        style: theme.textTheme.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(onPressed: _close, child: Text(l.quickAddDone)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: TextField(
                  key: const Key('quick-add-name'),
                  controller: _titleController,
                  focusNode: _titleFocus,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _add(),
                  onChanged: (_) => setState(() {}),
                  style: theme.textTheme.titleMedium,
                  decoration: InputDecoration(hintText: l.quickAddHint),
                ),
              ),
              const SizedBox(height: 12),

              // Everything optional: one chip each, showing its value once set.
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    _QuantityChip(
                      value: _quantity,
                      onChanged: (v) => setState(() => _quantity = v),
                    ),
                    const SizedBox(width: 8),
                    _OptionChip(
                      icon: Icons.photo_camera_outlined,
                      label: _photos.isEmpty
                          ? l.quickAddPhoto
                          : l.quickAddPhotos(_photos.length),
                      isSet: _photos.isNotEmpty,
                      onTap: _takePhoto,
                      onClear: () => setState(_photos.clear),
                    ),
                    const SizedBox(width: 8),
                    _OptionChip(
                      icon: Icons.category_outlined,
                      label: _category ?? l.quickAddCategory,
                      isSet: _category != null,
                      onTap: () => setState(
                          () => _choosingCategory = !_choosingCategory),
                      onClear: () => setState(() => _category = null),
                    ),
                    const SizedBox(width: 8),
                    _OptionChip(
                      icon: Icons.event_outlined,
                      label: _bestBefore == null
                          ? l.fieldPresetExpiry
                          : l.quickAddUntil(DateFormat.yMd(l.localeName)
                              .format(_bestBefore!)),
                      isSet: _bestBefore != null,
                      onTap: _pickDate,
                      onClear: () => setState(() => _bestBefore = null),
                    ),
                    const SizedBox(width: 8),
                    _OptionChip(
                      icon: Icons.notes,
                      label: l.quickAddNote,
                      isSet: _showNote,
                      onTap: () => setState(() => _showNote = true),
                      onClear: () => setState(() {
                        _showNote = false;
                        _noteController.clear();
                      }),
                    ),
                    const SizedBox(width: 8),
                    _OptionChip(
                      icon: Icons.barcode_reader,
                      label: _barcode ?? l.quickAddBarcode,
                      isSet: _barcode != null,
                      onTap: _scanBarcode,
                      onClear: () => setState(() => _barcode = null),
                    ),
                    const SizedBox(width: 8),
                    _OptionChip(
                      icon: Icons.place_outlined,
                      label: _placeName ?? l.quickAddPlace,
                      isSet: _placeName != null,
                      onTap: _choosePlace,
                    ),
                  ],
                ),
              ),

              if (_choosingCategory)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in categories)
                        ChoiceChip(
                          label: Text(name),
                          selected: name == _category,
                          onSelected: (_) => setState(() {
                            _category = name;
                            _choosingCategory = false;
                          }),
                        ),
                    ],
                  ),
                ),
              if (_showNote)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: TextField(
                    controller: _noteController,
                    textCapitalization: TextCapitalization.sentences,
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(hintText: l.quickAddNote),
                  ),
                ),
              if (_failed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: Text(
                    _added.isNotEmpty && !_saving
                        ? l.quickAddExtrasFailed
                        : l.genericError,
                    style: TextStyle(color: scheme.error),
                  ),
                ),

              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                child: FilledButton(
                  key: const Key('quick-add-submit'),
                  onPressed: canAdd ? _add : null,
                  child: _saving
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: scheme.onPrimary),
                        )
                      : Text(l.add),
                ),
              ),

              if (_added.isNotEmpty) ...[
                const Divider(height: 24, indent: 24, endIndent: 24),
                for (final item in _added.take(4))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 12, 0),
                    child: Row(
                      children: [
                        Icon(Icons.check, size: 18, color: scheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item.quantity > 1
                                ? '${item.quantity} × ${item.title}'
                                : item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        CodeBadge(code: toAlphaCode(item.itemNumber)),
                        IconButton(
                          icon: const Icon(Icons.print_outlined),
                          tooltip: l.brotherPrintLabel,
                          onPressed: () => printEntityLabel(
                            context,
                            data: 'ORG:I:${item.itemNumber}',
                            code: toAlphaCode(item.itemNumber),
                            title: item.title,
                            isItem: true,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// One optional detail. Unset it invites a tap; set it shows its value and
/// can be cleared.
class _OptionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSet;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _OptionChip({
    required this.icon,
    required this.label,
    required this.isSet,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InputChip(
      avatar: Icon(icon,
          size: 18,
          color: isSet ? scheme.onPrimaryContainer : scheme.onSurfaceVariant),
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 160),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      selected: isSet,
      showCheckmark: false,
      onPressed: onTap,
      onDeleted: isSet ? onClear : null,
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}

/// The number of pieces, adjustable without leaving the keyboard.
class _QuantityChip extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const _QuantityChip({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: value > 1 ? scheme.primaryContainer : scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const Key('quick-add-less'),
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove, size: 20),
            visualDensity: VisualDensity.compact,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24),
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
          IconButton(
            key: const Key('quick-add-more'),
            onPressed: () => onChanged(value + 1),
            icon: const Icon(Icons.add, size: 20),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
