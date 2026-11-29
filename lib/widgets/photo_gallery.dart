import 'package:organizer/l10n/app_localizations.dart';
import '../services/photo_urls.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../models/item_photo.dart';

/// A horizontal scrollable photo gallery for items.
///
/// Displays thumbnails from Supabase storage, supports full-screen viewing,
/// adding photos via camera or gallery, and deleting photos with confirmation.
class PhotoGallery extends StatefulWidget {
  final String itemId;
  final String householdId;
  final bool readOnly;

  const PhotoGallery({
    super.key,
    required this.itemId,
    required this.householdId,
    this.readOnly = false,
  });

  @override
  State<PhotoGallery> createState() => _PhotoGalleryState();
}

class _PhotoGalleryState extends State<PhotoGallery> {
  final _supabase = Supabase.instance.client;
  final _picker = ImagePicker();
  List<ItemPhoto> _photos = [];
  Map<String, String> _urls = {};
  bool _isLoading = true;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  Future<void> _loadPhotos() async {
    setState(() => _isLoading = true);

    try {
      final rows = await _supabase
          .from('item_photos')
          .select()
          .eq('item_id', widget.itemId)
          .order('created_at');
      _photos = (rows as List).map((r) => ItemPhoto.fromJson(r)).toList();
      _urls = await PhotoUrls.sign(
          _photos.map((p) => p.storagePath).toList());
    } catch (_) {
      // Silently fail
    }

    if (mounted) setState(() => _isLoading = false);
  }

  String _url(String storagePath) => _urls[storagePath] ?? '';

  Future<void> _addPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _isUploading = true);

      final fileExt = picked.path.split('.').last;
      final fileName = '${const Uuid().v4()}.$fileExt';
      final storagePath = '${widget.householdId}/${widget.itemId}/$fileName';

      final fileBytes = await picked.readAsBytes();
      await _supabase.storage.from('item-photos').uploadBinary(
            storagePath,
            fileBytes,
            fileOptions: const FileOptions(upsert: true),
          );

      await _supabase.from('item_photos').insert({
        'item_id': widget.itemId,
        'storage_path': storagePath,
        'file_name': fileName,
      });

      await _loadPhotos();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.photoUploadFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _deletePhoto(ItemPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppLocalizations.of(context)!.photoDeleteTitle),
        content: Text(AppLocalizations.of(context)!.photoDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppLocalizations.of(context)!.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            child: Text(AppLocalizations.of(context)!.delete),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _supabase.storage.from('item-photos').remove([photo.storagePath]);
      await _supabase.from('item_photos').delete().eq('id', photo.id);
      await _loadPhotos();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.photoDeleteFailed)),
        );
      }
    }
  }

  void _showFullScreen(ItemPhoto photo) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _FullScreenPhoto(
          imageUrl: _url(photo.storagePath),
          fileName: photo.fileName,
        ),
      ),
    );
  }

  void _showAddPhotoSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: Text(AppLocalizations.of(context)!.photoTake),
              onTap: () {
                Navigator.of(ctx).pop();
                _addPhoto(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(AppLocalizations.of(context)!.photoChoose),
              onTap: () {
                Navigator.of(ctx).pop();
                _addPhoto(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_photos.isEmpty && widget.readOnly) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 120,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          // Add photo button (edit mode only)
          if (!widget.readOnly)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _isUploading
                  ? Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : InkWell(
                      onTap: _showAddPhotoSheet,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                            style: BorderStyle.solid,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Foto hinzufügen',
                              style: Theme.of(context).textTheme.labelSmall,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
            ),

          // Photo thumbnails
          for (final photo in _photos)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => _showFullScreen(photo),
                onLongPress: widget.readOnly ? null : () => _deletePhoto(photo),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    children: [
                      Image.network(
                        _url(photo.storagePath),
                        width: 100,
                        height: 100,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 100,
                          height: 100,
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: Icon(
                            Icons.broken_image,
                            color: Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                      // Delete button overlay (edit mode only)
                      if (!widget.readOnly)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () => _deletePhoto(photo),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Full-screen photo viewer.
class _FullScreenPhoto extends StatelessWidget {
  final String imageUrl;
  final String fileName;

  const _FullScreenPhoto({
    required this.imageUrl,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(
          fileName,
          style: const TextStyle(fontSize: 14),
        ),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.network(
            imageUrl,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Icon(
              Icons.broken_image,
              color: Colors.white54,
              size: 64,
            ),
          ),
        ),
      ),
    );
  }
}
