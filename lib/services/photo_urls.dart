import 'package:supabase_flutter/supabase_flutter.dart';

/// Links to item photos.
///
/// Photos are private to their household, so they are read through signed
/// links that work for a limited time and only for whoever may see the photo.
class PhotoUrls {
  PhotoUrls._();

  static const bucket = 'item-photos';
  static const _validFor = Duration(hours: 6);

  /// A signed link for each of [storagePaths]; paths the person may not read
  /// are left out.
  static Future<Map<String, String>> sign(List<String> storagePaths) async {
    if (storagePaths.isEmpty) return const {};
    final signed = await Supabase.instance.client.storage
        .from(bucket)
        .createSignedUrls(storagePaths, _validFor.inSeconds);
    return {
      for (final entry in signed)
        if (entry.signedUrl.isNotEmpty) entry.path: entry.signedUrl,
    };
  }
}
