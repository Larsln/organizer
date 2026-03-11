import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/box.dart';
import '../../models/cabinet.dart';
import '../../providers/category_tag_provider.dart';
import '../../providers/household_provider.dart';
import '../../services/box_service.dart';
import '../../services/cabinet_service.dart';
import '../../services/item_service.dart';
import '../../widgets/tag_selector.dart';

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
  String? _selectedCategory;
  final _quantityController = TextEditingController(text: '1');
  final _colorController = TextEditingController();
  final _notesController = TextEditingController();
  final _priceController = TextEditingController();
  final _currencyController = TextEditingController(text: 'EUR');

  List<String> _tags = [];
  String? _selectedCabinetId;
  String? _selectedBoxId;
  DateTime? _purchaseDate;
  DateTime? _warrantyUntil;
  List<Cabinet> _cabinets = [];
  List<ItemBox> _boxes = [];
  bool _isLoading = false;
  bool _isLoadingData = true;

  @override
  void initState() {
    super.initState();
    _selectedCabinetId = widget.cabinetId;
    _selectedBoxId = widget.boxId;
    _loadFormData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _quantityController.dispose();
    _colorController.dispose();
    _notesController.dispose();
    _priceController.dispose();
    _currencyController.dispose();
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
        final item = await _itemService.getItem(widget.itemId!);
        _titleController.text = item.title;
        _descriptionController.text = item.description ?? '';
        _selectedCategory = item.category;
        _quantityController.text = item.quantity.toString();
        _colorController.text = item.color ?? '';
        _notesController.text = item.notes ?? '';
        _tags = List.from(item.tags);
        _selectedCabinetId = item.cabinetId;
        _selectedBoxId = item.boxId;
        _purchaseDate = item.purchaseDate;
        _warrantyUntil = item.warrantyUntil;
        if (item.purchasePrice != null) {
          _priceController.text = item.purchasePrice!.toStringAsFixed(2);
        }
        if (item.purchaseCurrency != null) {
          _currencyController.text = item.purchaseCurrency!;
        }
      }

      if (mounted) {
        setState(() {
          _cabinets = cabinets;
          _boxes = boxes;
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

  Future<void> _selectDate(BuildContext context, bool isWarranty) async {
    final initialDate = isWarranty
        ? (_warrantyUntil ?? DateTime.now().add(const Duration(days: 365)))
        : (_purchaseDate ?? DateTime.now());

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        if (isWarranty) {
          _warrantyUntil = picked;
        } else {
          _purchaseDate = picked;
        }
      });
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final household =
        Provider.of<HouseholdProvider>(context, listen: false).currentHousehold;
    if (household == null) return;

    setState(() => _isLoading = true);

    try {
      final price = _priceController.text.trim().isNotEmpty
          ? double.tryParse(_priceController.text.trim())
          : null;

      if (widget.isEditing) {
        final fields = <String, dynamic>{
          'title': _titleController.text.trim(),
          'description': _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          'category': _selectedCategory,
          'tags': _tags,
          'quantity': int.tryParse(_quantityController.text.trim()) ?? 1,
          'color': _colorController.text.trim().isEmpty
              ? null
              : _colorController.text.trim(),
          'notes': _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
          'cabinet_id': _selectedCabinetId,
          'box_id': _selectedBoxId,
          'purchase_date': _purchaseDate?.toIso8601String(),
          'purchase_price': price,
          'purchase_currency': price != null
              ? _currencyController.text.trim()
              : null,
          'warranty_until': _warrantyUntil?.toIso8601String(),
        };

        await _itemService.updateItem(widget.itemId!, fields);
      } else {
        await _itemService.createItem(
          household.id,
          _titleController.text.trim(),
          boxId: _selectedBoxId,
          cabinetId: _selectedCabinetId,
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          category: _selectedCategory,
          tags: _tags.isEmpty ? null : _tags,
          quantity: int.tryParse(_quantityController.text.trim()) ?? 1,
          color: _colorController.text.trim().isEmpty
              ? null
              : _colorController.text.trim(),
          purchaseDate: _purchaseDate,
          purchasePrice: price,
          purchaseCurrency: price != null
              ? _currencyController.text.trim()
              : null,
          warrantyUntil: _warrantyUntil,
          notes: _notesController.text.trim().isEmpty
              ? null
              : _notesController.text.trim(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing ? 'Item updated.' : 'Item created.'),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditing ? 'Failed to update item.' : 'Failed to create item.',
            ),
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Item' : 'New Item'),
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
                    // Title
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(
                        labelText: 'Title *',
                        hintText: 'e.g., USB Cable',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.label_outline),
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

                    // Category
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCategory,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('No category'),
                        ),
                        ...context
                            .watch<CategoryTagProvider>()
                            .itemCategories
                            .map((c) => DropdownMenuItem(
                                  value: c.name,
                                  child: Text(c.name),
                                )),
                      ],
                      onChanged: (value) =>
                          setState(() => _selectedCategory = value),
                    ),
                    const SizedBox(height: 16),

                    // Description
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

                    // Quantity and Color row
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _quantityController,
                            decoration: const InputDecoration(
                              labelText: 'Quantity',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.numbers),
                            ),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value != null && value.isNotEmpty) {
                                final qty = int.tryParse(value);
                                if (qty == null || qty < 1) {
                                  return 'Must be 1 or more.';
                                }
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TextFormField(
                            controller: _colorController,
                            decoration: const InputDecoration(
                              labelText: 'Color',
                              hintText: '#FF5733',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.color_lens_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Tags
                    Text('Tags', style: theme.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    TagSelector(
                      selected: _tags,
                      onChanged: (tags) => setState(() => _tags = tags),
                    ),
                    const SizedBox(height: 16),

                    // Location - Cabinet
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
                          if (value != null) _selectedBoxId = null;
                        });
                      },
                    ),
                    const SizedBox(height: 16),

                    // Location - Box
                    DropdownButtonFormField<String>(
                      initialValue: _selectedBoxId,
                      decoration: const InputDecoration(
                        labelText: 'Box (optional)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.inventory_2),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('No box'),
                        ),
                        ..._boxes.map((box) {
                          return DropdownMenuItem(
                            value: box.id,
                            child: Text(box.title),
                          );
                        }),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedBoxId = value);
                      },
                    ),
                    const SizedBox(height: 24),

                    // Purchase info section
                    Text('Purchase Information',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        )),
                    const SizedBox(height: 12),

                    // Purchase Date
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: theme.colorScheme.outline),
                      ),
                      leading: const Icon(Icons.calendar_today),
                      title: Text(_purchaseDate != null
                          ? _formatDate(_purchaseDate!)
                          : 'Purchase Date'),
                      trailing: _purchaseDate != null
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () =>
                                  setState(() => _purchaseDate = null),
                            )
                          : null,
                      onTap: () => _selectDate(context, false),
                    ),
                    const SizedBox(height: 12),

                    // Price and Currency
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _priceController,
                            decoration: const InputDecoration(
                              labelText: 'Price',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.attach_money),
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _currencyController,
                            decoration: const InputDecoration(
                              labelText: 'Currency',
                              border: OutlineInputBorder(),
                            ),
                            textCapitalization: TextCapitalization.characters,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Warranty Date
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: theme.colorScheme.outline),
                      ),
                      leading: const Icon(Icons.verified_user_outlined),
                      title: Text(_warrantyUntil != null
                          ? _formatDate(_warrantyUntil!)
                          : 'Warranty Until'),
                      trailing: _warrantyUntil != null
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () =>
                                  setState(() => _warrantyUntil = null),
                            )
                          : null,
                      onTap: () => _selectDate(context, true),
                    ),
                    const SizedBox(height: 16),

                    // Notes
                    TextFormField(
                      controller: _notesController,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        hintText: 'Additional notes...',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.notes_outlined),
                      ),
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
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
                          : Text(widget.isEditing ? 'Save Changes' : 'Create Item'),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
    );
  }
}
