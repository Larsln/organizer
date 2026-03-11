import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../providers/household_provider.dart';
import '../../services/cabinet_service.dart';

class CabinetFormScreen extends StatefulWidget {
  final String? cabinetId;

  const CabinetFormScreen({super.key, this.cabinetId});

  bool get isEditing => cabinetId != null;

  @override
  State<CabinetFormScreen> createState() => _CabinetFormScreenState();
}

class _CabinetFormScreenState extends State<CabinetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cabinetService = CabinetService();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();

  bool _isLoading = false;
  bool _isLoadingCabinet = false;

  @override
  void initState() {
    super.initState();
    if (widget.isEditing) {
      _loadCabinet();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _loadCabinet() async {
    setState(() => _isLoadingCabinet = true);

    try {
      final cabinet = await _cabinetService.getCabinet(widget.cabinetId!);
      if (mounted) {
        _titleController.text = cabinet.title;
        _descriptionController.text = cabinet.description ?? '';
        _locationController.text = cabinet.location ?? '';
        setState(() => _isLoadingCabinet = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to load cabinet.')),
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
        await _cabinetService.updateCabinet(
          widget.cabinetId!,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          location: _locationController.text.trim().isEmpty
              ? null
              : _locationController.text.trim(),
        );
      } else {
        await _cabinetService.createCabinet(
          household.id,
          _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          location: _locationController.text.trim().isEmpty
              ? null
              : _locationController.text.trim(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.isEditing ? 'Cabinet updated.' : 'Cabinet created.'),
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.isEditing
                  ? 'Failed to update cabinet.'
                  : 'Failed to create cabinet.',
            ),
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Cabinet' : 'New Cabinet'),
      ),
      body: _isLoadingCabinet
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
                        hintText: 'e.g., Kitchen Cabinet',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.kitchen),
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
                      controller: _locationController,
                      decoration: const InputDecoration(
                        labelText: 'Location',
                        hintText: 'e.g., Kitchen, Living Room',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.location_on_outlined),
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
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isLoading ? null : _save,
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(widget.isEditing ? 'Save Changes' : 'Create Cabinet'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
