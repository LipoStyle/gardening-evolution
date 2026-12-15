import 'dart:math';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_theme.dart';
import 'common.dart' show db;

/// Ιδιωτικός «κουβάς» στη Supabase για τις φωτογραφίες που ανεβάζεις εσύ.
/// Τον φτιάχνει το supabase/007_plant_photos.sql.
const plantPhotoBucket = 'plant-photos';

/// Οι φωτογραφίες που ανεβαίνουν στη Supabase αποθηκεύονται στη βάση
/// ως "storage:<όνομα αρχείου>". Οι υπόλοιπες είναι κανονικοί σύνδεσμοι.
const _storagePrefix = 'storage:';

bool isStoredPhoto(String? ref) => ref != null && ref.startsWith(_storagePrefix);

String? storedPhotoPath(String? ref) => isStoredPhoto(ref) ? ref!.substring(_storagePrefix.length) : null;

final _signedUrls = <String, Future<String>>{};

/// Ο κουβάς είναι ιδιωτικός, άρα για να φανεί μια φωτογραφία του
/// χρειάζεται προσωρινός υπογεγραμμένος σύνδεσμος (ισχύει 1 μέρα).
Future<String> resolvePhotoUrl(String ref) {
  final path = storedPhotoPath(ref);
  if (path == null) return Future.value(ref);
  return _signedUrls.putIfAbsent(ref, () async {
    try {
      return await db.storage.from(plantPhotoBucket).createSignedUrl(path, 60 * 60 * 24);
    } catch (_) {
      _signedUrls.remove(ref);
      rethrow;
    }
  });
}

/// Ανεβάζει μια φωτογραφία από την κάμερα ή τη συλλογή.
/// Επιστρέφει την τιμή για το photo_url ή null αν ακυρώθηκε.
Future<String?> pickAndUploadPlantPhoto(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 82,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final dot = file.name.lastIndexOf('.');
  final ext = dot > 0 ? file.name.substring(dot + 1).toLowerCase() : 'jpg';
  final rand = Random().nextInt(1 << 30).toRadixString(16);
  final path = '${DateTime.now().millisecondsSinceEpoch}-$rand.$ext';
  await db.storage.from(plantPhotoBucket).uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: file.mimeType ?? 'image/${ext == 'jpg' ? 'jpeg' : ext}'),
      );
  return '$_storagePrefix$path';
}

/// Σβήνει από τη Supabase μια φωτογραφία που δεν χρησιμοποιείται πια.
/// Αν αποτύχει δεν πειράζει: μένει απλώς ένα αχρησιμοποίητο αρχείο.
Future<void> deleteStoredPhoto(String? ref) async {
  final path = storedPhotoPath(ref);
  if (path == null) return;
  _signedUrls.remove(ref);
  try {
    await db.storage.from(plantPhotoBucket).remove([path]);
  } catch (_) {}
}

/// Δείχνει τη φωτογραφία ενός φυτού (σύνδεσμος ή αρχείο της Supabase).
/// Αν δεν υπάρχει ή δεν φορτώνει, δείχνει ένα εικονίδιο.
class PlantPhoto extends StatelessWidget {
  const PlantPhoto(
    this.photoRef, {
    super.key,
    this.width,
    this.height,
    this.radius = 12,
    this.fit = BoxFit.cover,
    this.icon = Icons.park_outlined,
  });

  final String? photoRef;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ref = photoRef;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: ref == null
            ? _placeholder()
            : FutureBuilder<String>(
                future: resolvePhotoUrl(ref),
                builder: (context, snap) {
                  if (snap.hasError) return _placeholder(broken: true);
                  if (!snap.hasData) return _placeholder(loading: true);
                  return Image.network(
                    snap.data!,
                    width: width,
                    height: height,
                    fit: fit,
                    // Στο web: αν ο server της εικόνας δεν επιτρέπει CORS,
                    // τη δείχνει ως απλό <img> αντί να αποτύχει.
                    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : _placeholder(loading: true),
                    errorBuilder: (context, error, stack) => _placeholder(broken: true),
                  );
                },
              ),
      ),
    );
  }

  Widget _placeholder({bool loading = false, bool broken = false}) {
    return Container(
      color: const Color(0xFFEEF2EC),
      alignment: Alignment.center,
      child: loading
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : Icon(broken ? Icons.broken_image_outlined : icon, color: AppColors.textMuted),
    );
  }
}

/// Η φωτογραφία σε όλη την οθόνη, με ζουμ.
class PlantPhotoViewer extends StatelessWidget {
  const PlantPhotoViewer({super.key, required this.photoRef, required this.title, this.credit});
  final String photoRef;
  final String title;
  final String? credit;

  static void open(BuildContext context, {required String photoRef, required String title, String? credit}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PlantPhotoViewer(photoRef: photoRef, title: title, credit: credit),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title),
      ),
      body: Column(
        children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 5,
              child: Center(child: PlantPhoto(photoRef, fit: BoxFit.contain, radius: 0)),
            ),
          ),
          if (credit != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text('Φωτογραφία: $credit',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}
