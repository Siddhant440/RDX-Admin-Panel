import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';

import '../core/utils/promotion_images.dart';

class UploadedPromotionImage {
  const UploadedPromotionImage({
    required this.url,
    required this.storagePath,
  });

  final String url;
  final String storagePath;
}

class PromotionImageService {
  Future<UploadedPromotionImage> uploadDefaultImage({
    required String seed,
    required String fileNamePrefix,
  }) async {
    final assetPath = defaultPromotionImageAssetFor(seed);
    final assetData = await rootBundle.load(assetPath);
    final bytes = assetData.buffer.asUint8List(
      assetData.offsetInBytes,
      assetData.lengthInBytes,
    );
    final extension = assetPath.split('.').last.toLowerCase();
    final safePrefix = fileNamePrefix
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final fileName = '${safePrefix.isEmpty ? 'promotion' : safePrefix}-'
        '${DateTime.now().microsecondsSinceEpoch}.$extension';

    return uploadBytes(
      bytes,
      fileName: fileName,
      contentType: 'image/$extension',
    );
  }

  Future<UploadedPromotionImage> uploadBytes(
    Uint8List bytes, {
    required String fileName,
    required String contentType,
  }) async {
    final storageRef =
        FirebaseStorage.instance.ref().child('menu_item_images/$fileName');
    final uploaded = await storageRef.putData(
      bytes,
      SettableMetadata(contentType: contentType),
    );

    try {
      return UploadedPromotionImage(
        url: await uploaded.ref.getDownloadURL(),
        storagePath: uploaded.ref.fullPath,
      );
    } catch (_) {
      try {
        await uploaded.ref.delete();
      } catch (error, stackTrace) {
        debugPrint(
          'Cleaning up an incomplete promotion image upload failed: '
          '$error\n$stackTrace',
        );
      }
      rethrow;
    }
  }

  Future<void> deleteUploadedImage(String storagePath) async {
    await FirebaseStorage.instance.ref(storagePath).delete();
  }

  Future<void> deleteStoredImageUrl(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl);
    if (uri == null) return;

    final isFirebaseStorageUrl = uri.scheme == 'gs' ||
        uri.host == 'firebasestorage.googleapis.com' ||
        uri.host == 'storage.googleapis.com';
    if (!isFirebaseStorageUrl) return;

    final reference = FirebaseStorage.instance.refFromURL(imageUrl);
    try {
      await reference.delete();
    } on FirebaseException catch (error) {
      if (error.code.replaceFirst('storage/', '') != 'object-not-found') {
        rethrow;
      }
    }
  }
}
