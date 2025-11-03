import 'dart:io';
import 'dart:math';
import 'package:flutter_remote_asset_manager/services/asset_management/app_asset.dart';
import 'package:flutter_remote_asset_manager/utils/md5_verifier.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

typedef AssetUrlResolver = String Function(AppAsset asset);
typedef FileProgressCallback = void Function(AppAsset asset, double progress);
typedef FileCompletedCallback = void Function(AppAsset asset, String statusMsg);
typedef FileFailedCallback = void Function(AppAsset asset, String error);
typedef OverallProgressCallback = void Function(int completed, int total);

class AssetLoader {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  AssetLoader._internal();
  static final AssetLoader _instance = AssetLoader._internal();
  factory AssetLoader() => _instance;
  static AssetLoader get instance => _instance;

  static Future<String> _localAssetPath(
    String filename, {
    String assetPath = "assets",
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final fullPath = p.join(dir.path, assetPath, filename);
    await Directory(p.dirname(fullPath)).create(recursive: true);
    return fullPath;
  }

  static Future<bool> isAssetCached(
    String filename, {
    String assetPath = "assets",
  }) async {
    final path = await _localAssetPath(filename, assetPath: assetPath);
    return File(path).exists();
  }

  static Future<File> downloadAsset({
    required String url,
    required String filename,
    String assetPath = "assets",
    Map<String, String>? headers,
    void Function(double progress)? onProgress,
    String? expectedHash,
    int retryAttempts = 3,
    Duration baseBackoff = const Duration(milliseconds: 400),
  }) async {
    final path = await _localAssetPath(filename, assetPath: assetPath);

    for (int attempt = 1; attempt <= max(1, retryAttempts); attempt++) {
      try {
        await _dio.download(
          url,
          path,
          options: Options(headers: headers),
          onReceiveProgress: (received, total) {
            if (onProgress != null && total > 0) {
              onProgress(received / total);
            } else {
              onProgress?.call(double.nan);
            }
          },
        );
        final file = File(path);
        if (expectedHash == null) return file;
        final isValid = await md5Verifier(file, expectedHash);
        if (!isValid) {
          throw Exception("MD5 hash mismatch for asset: $filename");
        }
        return file;
      } catch (e) {
        if (attempt >= retryAttempts) rethrow;
        await Future.delayed(baseBackoff * attempt);
      }
    }
    throw Exception('Unexpected download error');
  }

  static Future<void> downloadAssetList({
    required List<AppAsset> assets,
    AssetUrlResolver? urlResolver,
    Map<String, String>? requestHeaders,
    String assetPath = "assets",
    int concurrency = 3,
    int retryAttempts = 3,
    Duration baseBackoff = const Duration(milliseconds: 400),
    FileProgressCallback? onFileProgress,
    FileCompletedCallback? onFileCompleted,
    OverallProgressCallback? onOverallProgress,
    FileFailedCallback? onFileFailed,
    void Function()? onAllCompleted,
  }) async {
    if (assets.isEmpty) {
      onAllCompleted?.call();
      return;
    }

    int idx = 0;
    int completed = 0;
    final total = assets.length;

    Future<void> worker() async {
      while (true) {
        if (idx >= total) break;
        final asset = assets[idx++];
        try {
          final url =
              urlResolver?.call(asset) ??
              asset.downloadUrl ??
              (asset.path.startsWith('http') ? asset.path : asset.url);

          if (url.isEmpty) {
            throw StateError("No URL available for asset: ${asset.id}");
          }

          final cached = await isAssetCached(asset.path, assetPath: assetPath);
          if (!cached) {
            await downloadAsset(
              url: url,
              filename: asset.path,
              assetPath: assetPath,
              expectedHash: asset.expectedHash,
              headers: requestHeaders,
              retryAttempts: retryAttempts,
              baseBackoff: baseBackoff,
              onProgress: (p) => onFileProgress?.call(asset, p),
            );
          }

          onFileCompleted?.call(asset, 'Downloaded ${asset.path}');
        } catch (e) {
          onFileFailed?.call(asset, e.toString());
        } finally {
          completed++;
          onOverallProgress?.call(completed, total);
        }
      }
    }

    final workers = List.generate(concurrency, (_) => worker());
    await Future.wait(workers);

    onAllCompleted?.call();
  }
}
