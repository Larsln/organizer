import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:organizer/l10n/app_localizations.dart';

import '../models/item_field.dart';
import '../services/field_service.dart';

/// Adds a property to an item or changes one it has.
///
/// Properties the household already uses are offered as chips, so the same
/// thing is not defined twice under different names; a few common ones are
/// offered from the start. A new property needs a name and a kind.
class FieldSheet extends StatefulWidget {
  final String itemId;
  final String itemTitle;
  final String householdId;

  /// Names of the item's categories, for "ask for this on every item of …".
  final List<String> categories;

  /// The value to change; null when adding.
  final ItemFieldValue? existing;

  /// A property to start with, e.g. one the item's category asks for.
  final FieldDefinition? preselect;

  /// Ids of properties the item already has a value for.
  final Set<String> usedFieldIds;

  const FieldSheet({
    super.key,
    required this.itemId,
    required this.itemTitle,
    required this.householdId,
    this.categories = const [],
    this.existing,
    this.preselect,
    this.usedFieldIds = const {},
  });

  /// Returns true if something was saved or removed.
  static Future<bool> show(
    BuildContext context, {
    required String itemId,
    required String itemTitle,
    required String householdId,
    List<String> categories = const [],
    ItemFieldValue? existing,
    FieldDefinition? preselect,
    Set<String> usedFieldIds = const {},
  }) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FieldSheet(
        itemId: itemId,
        itemTitle: itemTitle,
        householdId: householdId,
        categories: categories,
        existing: existing,
        preselect: preselect,
        usedFieldIds: usedFieldIds,
      ),
    );
    return changed ?? false;
  }

  @override
  State<FieldSheet> createState() => _FieldSheetState();
}

/// A property offered before the household has defined it.
class _Preset {
  final String name;
  final FieldKind kind;
  final String unit;
  final String? role;

  const _Preset(this.name, this.kind, {this.unit = '', this.role});
}

class _FieldSheetState extends State<FieldSheet> {
  final _service = FieldService();
  final _nameController = TextEditingController();
  final _unitController = TextEditingController();
  final _valueController = TextEditingController();

  List<FieldDefinition> _definitions = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  FieldDefinition? _field;
  _Preset? _preset;
  bool _creating = false;

  FieldKind _kind = FieldKind.text;
  bool _isExpiry = false;
  DateTime? _date;
  bool _bool = true;
  bool _askForCategory = false;

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _field = existing.field;
      _kind = existing.field.kind;
      _date = existing.date;
      _bool = existing.boolean ?? true;
      _valueController.text = existing.text ??
          (existing.number == null
              ? ''
              : existing.numberText
                  .replaceAll(' ${existing.field.unit}', '')
                  .trim());
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _valueController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final definitions = await _service.getDefinitions(widget.householdId);
      if (!mounted) return;
      setState(() {
        _definitions = definitions
            .where((d) => !widget.usedFieldIds.contains(d.id))
            .toList();
        _loading = false;
        final wanted = widget.preselect;
        if (wanted != null) _select(wanted);
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<_Preset> _presets(AppLocalizations l) {
    final taken = {
      for (final d in _definitions) d.name.toLowerCase(),
    };
    return [
      _Preset(l.fieldPresetExpiry, FieldKind.date,
          role: FieldDefinition.roleExpiry),
      _Preset(l.fieldPresetVolume, FieldKind.number, unit: 'ml'),
      _Preset(l.fieldPresetWeight, FieldKind.number, unit: 'g'),
      _Preset(l.fieldPresetSerial, FieldKind.text),
    ].where((p) => !taken.contains(p.name.toLowerCase())).toList();
  }

  void _select(FieldDefinition field) {
    _field = field;
    _preset = null;
    _creating = false;
    _kind = field.kind;
  }

  void _selectPreset(_Preset preset) {
    _field = null;
    _preset = preset;
    _creating = false;
    _kind = preset.kind;
  }

  void _startCreating() {
    _field = null;
    _preset = null;
    _creating = true;
    _kind = FieldKind.text;
    _isExpiry = false;
  }

  String get _unit =>
      _field?.unit ?? _preset?.unit ?? _unitController.text.trim();

  Object? get _input => switch (_kind) {
        FieldKind.text || FieldKind.number => _valueController.text,
        FieldKind.date => _date,
        FieldKind.boolean => _bool,
      };

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 30),
      lastDate: DateTime(now.year + 50),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context)!;
    final columns = ItemFieldValue.columnsFor(_kind, _input);
    if (columns == null) {
      setState(() => _error = l.fieldValueMissing);
      return;
    }
    if (_creating && _nameController.text.trim().isEmpty) {
      setState(() => _error = l.fieldNameMissing);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      var field = _field;
      if (field == null) {
        final preset = _preset;
        field = await _service.createDefinition(
          householdId: widget.householdId,
          name: preset?.name ?? _nameController.text,
          kind: _kind,
          unit: _kind == FieldKind.number ? _unit : '',
          role: preset?.role ??
              (_kind == FieldKind.date && _isExpiry
                  ? FieldDefinition.roleExpiry
                  : null),
        );
      }
      await _service.setValue(widget.itemId, field.id, columns);
      if (_askForCategory) {
        await _service.linkToCategories(
            widget.householdId, field.id, widget.categories);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l.fieldSaveFailed;
        });
      }
    }
  }

  Future<void> _remove() async {
    final l = AppLocalizations.of(context)!;
    setState(() => _saving = true);
    try {
      await _service.deleteValue(widget.itemId, widget.existing!.field.id);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = l.fieldSaveFailed;
        });
      }
    }
  }

  String _kindLabel(AppLocalizations l, FieldKind kind) => switch (kind) {
        FieldKind.text => l.fieldKindText,
        FieldKind.number => l.fieldKindNumber,
        FieldKind.date => l.fieldKindDate,
        FieldKind.boolean => l.fieldKindBoolean,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final chosen = _field != null || _preset != null || _creating;
    final name = _field?.name ?? _preset?.name;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _editing ? widget.existing!.field.name : l.fieldAddTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              l.fieldFor(widget.itemTitle),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (!_editing)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in _definitions)
                      ChoiceChip(
                        label: Text(d.name),
                        selected: _field?.id == d.id,
                        onSelected: _saving
                            ? null
                            : (_) => setState(() => _select(d)),
                      ),
                    for (final p in _presets(l))
                      ChoiceChip(
                        label: Text(p.name),
                        selected: _preset?.name == p.name,
                        onSelected: _saving
                            ? null
                            : (_) => setState(() => _selectPreset(p)),
                      ),
                    ChoiceChip(
                      avatar: _creating ? null : const Icon(Icons.add, size: 18),
                      label: Text(l.fieldNew),
                      selected: _creating,
                      onSelected: _saving
                          ? null
                          : (_) => setState(_startCreating),
                    ),
                  ],
                ),
              if (_creating) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: l.fieldName),
                ),
                const SizedBox(height: 12),
                SegmentedButton<FieldKind>(
                  showSelectedIcon: false,
                  segments: [
                    for (final kind in FieldKind.values)
                      ButtonSegment(
                          value: kind, label: Text(_kindLabel(l, kind))),
                  ],
                  selected: {_kind},
                  onSelectionChanged: (s) => setState(() => _kind = s.first),
                ),
                if (_kind == FieldKind.date)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.fieldIsExpiry),
                    value: _isExpiry,
                    onChanged: (v) => setState(() => _isExpiry = v),
                  ),
              ],
              if (chosen) ...[
                const SizedBox(height: 16),
                _valueInput(l, theme, name),
              ],
              if (chosen && !_editing && widget.categories.isNotEmpty)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                      l.fieldAskForCategory(widget.categories.join(', '))),
                  value: _askForCategory,
                  onChanged: (v) =>
                      setState(() => _askForCategory = v ?? false),
                ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: scheme.error)),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: chosen && !_saving ? _save : null,
                child: Text(l.save),
              ),
              if (_editing) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _saving ? null : _remove,
                  style: TextButton.styleFrom(foregroundColor: scheme.error),
                  child: Text(l.fieldRemove),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _valueInput(AppLocalizations l, ThemeData theme, String? name) {
    final label = name ?? l.fieldValue;
    switch (_kind) {
      case FieldKind.text:
        return TextField(
          controller: _valueController,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: label),
        );
      case FieldKind.number:
        final fixedUnit = _field?.unit ?? _preset?.unit;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: TextField(
                controller: _valueController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: label,
                  suffixText:
                      fixedUnit == null || fixedUnit.isEmpty ? null : fixedUnit,
                ),
              ),
            ),
            if (_creating) ...[
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _unitController,
                  decoration: InputDecoration(labelText: l.fieldUnit),
                ),
              ),
            ],
          ],
        );
      case FieldKind.date:
        return OutlinedButton.icon(
          onPressed: _pickDate,
          icon: const Icon(Icons.event_outlined),
          label: Text(_date == null
              ? l.fieldPickDate(label)
              : '$label: ${DateFormat.yMd(l.localeName).format(_date!)}'),
        );
      case FieldKind.boolean:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: _bool,
          onChanged: (v) => setState(() => _bool = v),
        );
    }
  }
}
