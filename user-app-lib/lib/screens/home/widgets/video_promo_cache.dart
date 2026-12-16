import 'dart:convert';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class CachedPromoVideo {
  const CachedPromoVideo({
    required this.name,
    required this.caption,
    required this.file,
    required this.mediaSignature,
  });

  final String name;
  final String caption;
  final File file;
  final String mediaSignature;
}

class VideoPromoCache {
  VideoPromoCache._();

  static final VideoPromoCache instance = VideoPromoCache._();

  static const _videoFolderPath = 'home_vid';

  Future<List<CachedPromoVideo>>? _loadFuture;

  Future<List<CachedPromoVideo>> loadVideos({
    required ValueChanged<List<CachedPromoVideo>> onCachedVideos,
  }) {
    return _loadFuture ??= _loadVideos(onCachedVideos);
  }

  Future<List<CachedPromoVideo>> _loadVideos(
    ValueChanged<List<CachedPromoVideo>> onCachedVideos,
  ) async {
    final directory = await getApplicationSupportDirectory();
    final cacheDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}promo_videos',
    );
    await cacheDirectory.create(recursive: true);

    final manifestFile = File(
      '${cacheDirectory.path}${Platform.pathSeparator}manifest.json',
    );
    final cached = await _readManifest(manifestFile, cacheDirectory);
    final cachedVideos = _toVideos(cached.values.toList());
    if (cachedVideos.isNotEmpty) onCachedVideos(cachedVideos);

    try {
      final listing =
          await FirebaseStorage.instance.ref(_videoFolderPath).listAll();
      final references = listing.items
          .where((reference) => _videoIndex(reference.name) != null)
          .toList()
        ..sort(
          (a, b) => _videoIndex(a.name)!.compareTo(_videoIndex(b.name)!),
        );
      final metadata = await Future.wait(
        references.map((reference) async {
          try {
            return (
              reference: reference,
              metadata: await reference.getMetadata(),
            );
          } on FirebaseException catch (error) {
            if (error.code == 'object-not-found') return null;
            rethrow;
          }
        }),
      );

      final updated = <_CachedVideoRecord>[];
      final videos = <CachedPromoVideo>[];
      for (final item in metadata
          .whereType<({Reference reference, FullMetadata metadata})>()) {
        final name = item.reference.fullPath;
        final old = cached[name];
        final caption = _captionFor(
          name,
          item.metadata.customMetadata,
        );
        final mediaSignature = jsonEncode([
          item.metadata.generation,
          item.metadata.md5Hash,
          item.metadata.size,
        ]);
        final destination = File(
          '${cacheDirectory.path}${Platform.pathSeparator}'
          '${Uri.encodeComponent(name)}.video',
        );

        var usableFile = destination;
        if (old == null ||
            old.mediaSignature != mediaSignature ||
            !await old.file.exists() ||
            (item.metadata.size != null &&
                await old.file.length() != item.metadata.size)) {
          final temporary = File('${destination.path}.download');
          try {
            if (await temporary.exists()) await temporary.delete();
            await item.reference.writeToFile(temporary);
            if (await destination.exists()) await destination.delete();
            usableFile = await temporary.rename(destination.path);
          } catch (error) {
            debugPrint(
              '[VideoPromoCache] Failed to cache $name: $error',
            );
            if (old == null || !await old.file.exists()) continue;
            usableFile = old.file;
          }
        }

        final record = _CachedVideoRecord(
          name: name,
          caption: caption,
          file: usableFile,
          mediaSignature: old != null && usableFile == old.file
              ? old.mediaSignature
              : mediaSignature,
        );
        updated.add(record);
        videos.addAll(_toVideos([record]));
      }

      await _writeManifest(manifestFile, updated);
      await _removeOrphanedFiles(cacheDirectory, updated);
      if (!_sameVideos(cachedVideos, videos)) onCachedVideos(videos);
      return videos;
    } catch (error) {
      debugPrint(
        '[VideoPromoCache] Could not check Storage; using cached videos: $error',
      );
      return cachedVideos;
    }
  }

  List<CachedPromoVideo> _toVideos(List<_CachedVideoRecord> records) {
    return records
        .where(
          (record) =>
              record.name.startsWith('$_videoFolderPath/') &&
              _videoIndex(record.name.split('/').last) != null &&
              record.file.existsSync(),
        )
        .map(
          (record) => CachedPromoVideo(
            name: record.name,
            caption: record.caption,
            file: record.file,
            mediaSignature: record.mediaSignature,
          ),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }

  bool _sameVideos(
    List<CachedPromoVideo> first,
    List<CachedPromoVideo> second,
  ) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index].name != second[index].name ||
          first[index].caption != second[index].caption ||
          first[index].mediaSignature != second[index].mediaSignature) {
        return false;
      }
    }
    return true;
  }

  Future<Map<String, _CachedVideoRecord>> _readManifest(
    File manifestFile,
    Directory cacheDirectory,
  ) async {
    if (!await manifestFile.exists()) return {};

    try {
      final data = jsonDecode(await manifestFile.readAsString());
      if (data is! List) return {};
      final records = <String, _CachedVideoRecord>{};
      for (final value in data.whereType<Map>()) {
        final record = Map<String, dynamic>.from(value);
        final name = record['name'];
        final fileName = record['fileName'];
        if (name is! String || fileName is! String) continue;
        records[name] = _CachedVideoRecord(
          name: name,
          caption: record['caption'] as String? ?? name,
          file: File(
            '${cacheDirectory.path}${Platform.pathSeparator}$fileName',
          ),
          mediaSignature: record['mediaSignature'] as String? ?? '',
        );
      }
      return records;
    } catch (error) {
      debugPrint('[VideoPromoCache] Could not read cache manifest: $error');
      return {};
    }
  }

  Future<void> _writeManifest(
    File manifestFile,
    List<_CachedVideoRecord> records,
  ) async {
    final temporary = File('${manifestFile.path}.tmp');
    await temporary.writeAsString(
      jsonEncode(
        records.map((record) {
          return {
            'name': record.name,
            'caption': record.caption,
            'fileName': record.file.uri.pathSegments.last,
            'mediaSignature': record.mediaSignature,
          };
        }).toList(),
      ),
      flush: true,
    );
    if (await manifestFile.exists()) await manifestFile.delete();
    await temporary.rename(manifestFile.path);
  }

  Future<void> _removeOrphanedFiles(
    Directory directory,
    List<_CachedVideoRecord> records,
  ) async {
    final retainedPaths = records.map((record) => record.file.path).toSet();
    await for (final entity in directory.list()) {
      if (entity is File &&
          entity.path !=
              '${directory.path}${Platform.pathSeparator}manifest.json' &&
          entity.path !=
              '${directory.path}${Platform.pathSeparator}manifest.json.tmp' &&
          !retainedPaths.contains(entity.path)) {
        await entity.delete();
      }
    }
  }

  String _captionFor(String name, Map<String, String>? customMetadata) {
    final caption = customMetadata?['caption']?.trim();
    if (caption != null && caption.isNotEmpty) return caption;
    final videoName = name.split('/').last;
    return switch (videoName) {
      'vid-1.mp4' => 'Fresh food, full of flavor',
      'vid-2.mp4' => 'Cooked fresh with care',
      'vid-3.mp4' => 'Quality you can taste',
      'vid-4.mp4' => 'Served fresh, right on time',
      'vid-1' => 'Fresh food, full of flavor',
      'vid-2' => 'Cooked fresh with care',
      'vid-3' => 'Quality you can taste',
      'vid-4' => 'Served fresh, right on time',
      _ => videoName.replaceFirst('vid-', '').replaceAll('.mp4', ''),
    };
  }

  int? _videoIndex(String name) {
    final match =
        RegExp(r'^vid-(\d+)(?:\.mp4)?$', caseSensitive: false).firstMatch(name);
    final index = match == null ? null : int.tryParse(match.group(1)!);
    return index != null && index >= 1 && index <= 4 ? index : null;
  }
}

class _CachedVideoRecord {
  const _CachedVideoRecord({
    required this.name,
    required this.caption,
    required this.file,
    required this.mediaSignature,
  });

  final String name;
  final String caption;
  final File file;
  final String mediaSignature;
}
