import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/images/image_clean.dart';

/// Chooses a photo from the gallery. The photo is made smaller by the picker
/// (at most 1280 px on a side, quality 85). A test replaces this class.
abstract interface class PhotoPicker {
  /// The bytes of the chosen photo, or null when the person chose nothing.
  Future<Uint8List?> pick();
}

class GalleryPhotoPicker implements PhotoPicker {
  @override
  Future<Uint8List?> pick() async {
    // The system photo chooser: the app reads only the photo that was chosen,
    // so no permission is needed (Android) and no prompt is shown (iOS).
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  }
}

final photoPickerProvider = Provider<PhotoPicker>((ref) => GalleryPhotoPicker());

/// The private folder of the app for photos of recipes: other apps do not see it.
final photoDirProvider = FutureProvider<String>((ref) async {
  final base = await getApplicationDocumentsDirectory();
  final dir = Directory('${base.path}/own_recipe_photos');
  await dir.create(recursive: true);
  return dir.path;
});

/// A file name that is safe to join to the folder: letters, digits, "_", then ".jpg" or ".png".
bool isSafePhotoName(String? name) => name != null && RegExp(r'^[A-Za-z0-9_]{1,80}\.(jpg|png)$').hasMatch(name);

/// Saves and deletes the photos in the folder.
class PhotoStore {
  PhotoStore(this.dir);

  final String dir;

  /// Saves a cleaned photo (see [cleanImage]); returns its file name. Every
  /// save has a new name, so a changed photo is never shown from the old cache.
  Future<String> save(String recipeId, Uint8List cleaned) async {
    final name = '${recipeId}_${DateTime.now().microsecondsSinceEpoch}.${photoExtension(cleaned)}';
    if (!isSafePhotoName(name)) throw ArgumentError('Unsafe photo name: $name');
    await File('$dir/$name').writeAsBytes(cleaned, flush: true);
    return name;
  }

  /// Deletes a photo; nothing happens when there is none or the name is not safe.
  Future<void> delete(String? name) async {
    if (!isSafePhotoName(name)) return;
    final file = File('$dir/$name');
    // A file that is still being read (a picture on the screen) may be locked for a
    // moment on some systems: try a few times, then let it be.
    for (var attempt = 0; attempt < 5; attempt++) {
      try {
        if (await file.exists()) await file.delete();
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  Future<bool> exists(String name) async {
    if (!isSafePhotoName(name)) return false;
    return File('$dir/$name').exists();
  }
}

final photoStoreProvider = FutureProvider<PhotoStore>((ref) async => PhotoStore(await ref.watch(photoDirProvider.future)));
