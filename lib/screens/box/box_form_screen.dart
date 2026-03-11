import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../models/cabinet.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';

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
  final _categoryController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _colorController = TextEditingController();

  String? _selectedCabinetId;
  String? _selectedParentBoxId;
  List<Cabinet> _cabinets = [];
  List<ItemBox> _availableBoxes = [];
  bool _isLoading = false;
  bool _isLoadingData = true;

  static const _presetColors = [
    {'name': 'Red', 'hex': '#F44336'},
    {'name': 'Blue', 'hex': '#2196F3'},
    {'name': 'Green', 'hex': '#4CAF50'},
    {'name': 'Orange', 'hex': '#FF9800'},
    {'name': 'Purple', 'hex': '#9C27B0'},
    {'name': 'Yellow', 'hex': '#FFEB3B'},
    {'name': 'Teal', 'hex': '#009688'},
    {'name': 'Pink', 'hex': '#E91E63'},
  ];

  @override
  void initState() {
    super.initState();
    _selectedCabinetId = widget.cabinetId;
    _selectedParentBoxId = widget.parentBoxId;
    _loadFormData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    _descriptionController.dispose();
    _colorController.dispose();
    super.dispose();
  }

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
        _categoryController.text = box.category ?? '';
        _descriptionController.text = box.description ?? '';
        _colorController.text = box.color ?? '';
        _selectedCabinetId = box.cabinetId;
        _selectedParentBoxId = box.parentBoxId;
      }

      if (mounted) {
        setState(() {
          _cabinets = cabinets;
          // Filter out current box from available parent boxes
          _availableBoxes = boxes.where((b) => b.id != widget.boxId).toList();
          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load form data.')),
        );
        context.pop();
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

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
          category: _categoryController.text.trim().isEmpty
              ? null
              : _categoryController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          color: _colorController.text.trim().isEmpty
              ? null
              : _colorController.text.trim(),
        );
      } else {
        await _boxService.createBox(
          household.id,
          _titleController.text.trim(),
          cabinetId: _selectedCabinetId,
          parentBoxId: _selectedParentBoxId,
          category: _categoryController.text.trim().isEmpty
              ? null
              : _categoryController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          color: _colorController.text.trim().isEmpty
              ? null
              : _colorController.text.trim(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing ? 'Box updated.' : 'Box created.'),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditing ? 'Failed to update box.' : 'Failed to create box.',
            ),
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Color? _parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    try {
      final h = hex.replaceFirst('#', '');
      if (h.length == 6) return Color(int.parse('FF$h', radix: 16));
      if (h.length == 8) return Color(int.parse(h, radix: 16));
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Box' : 'New Box'),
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
                      decoration: const InputDecoration(
                        labelText: 'Title *',
                        hintText: 'e.g., Electronics Box',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.inventory_2),
                      ),
                      textCapitalization: TextCapitalization.words,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a title.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _categoryController,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        hintText: 'e.g., Electronics, Tools',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Optional description',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.description_outlined),
                      ),
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: 16),

                    // Color picker
                    Text('Color', style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _presetColors.map((preset) {
                        final color = _parseColor(preset['hex']);
                        final isSelected = _colorController.text == preset['hex'];
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _colorController.text =
                                  isSelected ? '' : preset['hex']!;
                            });
                          },
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                              border: isSelected
                                  ? Border.all(
                                      color: Theme.of(context).colorScheme.onSurface,
                                      width: 3,
                                    )
                                  : Border.all(
                                      color: Theme.of(context).colorScheme.outline,
                                      width: 1,
                                    ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 16),

                    // Location picker - Cabinet
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCabinetId,
                      decoration: const InputDecoration(
                        labelText: 'Cabinet (optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.kitchen),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('No cabinet'),
                        ),
                        ..._cabinets.map((cabinet) {
                          return DropdownMenuItem(
                            value: cabinet.id,
                            child: Text(cabinet.title),
                          );
                        }),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedCabinetId = value;
                          // Clear parent box if setting a cabinet
                          if (value != null) {
                            _selectedParentBoxId = null;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Location picker - Parent Box
                    DropdownButtonFormField<String>(
                      initialValue: _selectedParentBoxId,
                      decoration: const InputDecoration(
                        labelText: 'Parent Box (optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.inventory_2),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('No parent box'),
                        ),
                        ..._availableBoxes.map((box) {
                          return DropdownMenuItem(
                            value: box.id,
                            child: Text(box.title),
                          );
                        }),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedParentBoxId = value;
                          // Clear cabinet if setting a parent box
                          if (value != null) {
                            _selectedCabinetId = null;
                          }
                        });
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isLoading ? null : _save,
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(widget.isEditing ? 'Save Changes' : 'Create Box'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
