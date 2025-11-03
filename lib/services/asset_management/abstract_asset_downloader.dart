import 'package:flutter_remote_asset_manager/persistance/file_handler.dart';
import 'package:flutter_remote_asset_manager/persistance/local_storage.dart';
import 'package:flutter_remote_asset_manager/register/asset_register.dart';
import 'package:flutter_remote_asset_manager/services/asset_management/app_asset.dart';
import 'package:flutter_remote_asset_manager/services/asset_management/asset_loader.dart';
import 'package:flutter_remote_asset_manager/utils/logger.dart';
import 'package:path_provider/path_provider.dart';

class AbstractAssetDownloader {
  int completed = 0;
  num totalBytesDownloaded = 0;
  double overallProgress = 0.0;
  List<AppAsset> failedAssets = [];
  List<AppAsset> assets = [];
  String globalAssetPath;
  Future<void> Function()? onBeforeAssetsDownloaded;

  num get totalBytesToDownload => assets
      .map((a) => (a.totalSize ?? 0))
      .fold<num>(0, (sum, n) => sum + n);

  AbstractAssetDownloader({this.globalAssetPath = '', this.onBeforeAssetsDownloaded});

  Future<void> downloadAssets(
    List<AppAsset>? appAssets, {
    void Function(double progress, AppAsset? asset, String? statusMsg)? onProgress,
    void Function(AppAsset asset, String? statusMsg)? onFileCompleted,
    void Function(AppAsset asset, String? error)? onFileFailed,
    void Function(String statusMsg)? onAllCompleted,
    void Function(String statusMsg)? onOverallProgress,
    void Function(String statusMsg, List<AppAsset> failedAssets)? onRetry,
    int retryAttempts = 3,
  }) {
    return Future.error("This method should be overridden by the implementing class");
  }

  /// Validate and sync asset cache with local DB
  Future<Map<String, AppAsset>> prepareAssets(List<AppAsset> allAvailableAssets) async {
    final dir = await getApplicationDocumentsDirectory();
    globalAssetPath = "${dir.path}/$globalAssetPath/";

    final loggedAssets = (await LocalStorage().getItems(tableName: globalAssetPath))
        .map((item) => AppAsset.fromJson(item))
        .toList();

    final loggedPaths = loggedAssets.map((a) => a.path).toSet();
    Logger.highlight("Loaded ${loggedAssets.length} logged assets from DB");

    final nonExistingPaths = await FileHandler.instance.checkFilesExist(
      filter: FileExistenceFilter.onlyNonExisting,
      filePaths: loggedPaths.toList(),
    );

    final validLoggedAssets = loggedAssets
        .where((asset) => !nonExistingPaths.contains(asset.path))
        .toList();

    Logger.info("Valid logged assets after existence check: ${validLoggedAssets.length}");

    final availableAssetsMap = {for (var asset in allAvailableAssets) asset.path: asset};
    final availablePaths = availableAssetsMap.keys.toSet();

    final unloggedPaths = availablePaths.difference(loggedPaths);
    final existingUnloggedPaths = await FileHandler.instance.checkFilesExist(
      filter: FileExistenceFilter.onlyExisting,
      filePaths: unloggedPaths.toList(),
    );

    final newlyFoundAssets = existingUnloggedPaths
        .map((path) => availableAssetsMap[path])
        .whereType<AppAsset>()
        .toList();

    final finalAssets = [...validLoggedAssets, ...newlyFoundAssets];

    await LocalStorage().deleteItemList(tableName: globalAssetPath, ids: []);
    await LocalStorage().insertItemList(
      tableName: globalAssetPath,
      items: finalAssets.map((e) => e.toJson()).toList(),
    );

    Logger.info("Assets synced to DB: ${finalAssets.length}");

    return {for (var asset in finalAssets) asset.id: asset};
  }

  Future<bool> isRequiredAssetsDownloaded() async {
    final missingPaths = await FileHandler.instance.checkFilesExist(
      filter: FileExistenceFilter.onlyNonExisting,
      filePaths: AssetRegister.instance.all,
    );

    Logger.test("Required assets check: ${missingPaths.isEmpty ? 'all present' : '${missingPaths.length} missing'}");
    if (missingPaths.isNotEmpty) Logger.info(missingPaths);

    return missingPaths.isEmpty;
  }

  Future<List<AppAsset>> getAssetsToDownload(List<AppAsset> assets) async {
    await onBeforeAssetsDownloaded?.call();
    final preparedAssets = await prepareAssets(assets);
    final assetsToDownload = assets.where((asset) => !preparedAssets.containsKey(asset.id)).toList();

    Logger.info("Assets to download: ${assetsToDownload.length} / ${assets.length}");
    this.assets = assetsToDownload;
    return assetsToDownload;
  }

  void cacheDownloadedAsset(AppAsset asset) {
    LocalStorage()
        .insertItem(
          id: asset.id,
          tableName: globalAssetPath,
          item: asset.toJson(),
        )
        .then((result) {
      if (result >= 0) Logger.info("Cached downloaded asset: ${asset.path}");
    });
  }
}

class AssetManagerDownloader extends AbstractAssetDownloader {
  @override
  Future<void> downloadAssets(
    List<AppAsset>? appAssets, {
    void Function(double progress, AppAsset? asset, String? statusMsg)? onProgress,
    void Function(AppAsset asset, String? statusMsg)? onFileCompleted,
    void Function(AppAsset asset, String? error)? onFileFailed,
    void Function(String statusMsg)? onAllCompleted,
    void Function(String statusMsg)? onOverallProgress,
    void Function(String statusMsg, List<AppAsset> failedAssets)? onRetry,
    int retryAttempts = 3,
  }) async {
    assets = await getAssetsToDownload(appAssets ?? []);

    await AssetLoader.downloadAssetList(
      assets: assets,
      retryAttempts: retryAttempts,
      onFileProgress: (asset, progress) {
        onProgress?.call(progress, asset, 'Downloading ${asset.path}');
      },
      onFileCompleted: (assetData, statusMsg) {
        final asset = assets.firstWhere(
          (a) => a.id == assetData.id || a.path == assetData.path,
          orElse: () => assetData,
        );

        completed += 1;
        totalBytesDownloaded += (asset.totalSize ?? 0);
        overallProgress =
            totalBytesToDownload > 0 ? totalBytesDownloaded / totalBytesToDownload : 1.0;

        onFileCompleted?.call(asset, statusMsg);
        cacheDownloadedAsset(asset);
      },
      onFileFailed: (asset, error) {
        failedAssets.add(asset);
        onFileFailed?.call(asset, error);
      },
      onOverallProgress: (done, total) {
        onOverallProgress?.call("Overall progress: done $done of total $total");
      },
      onAllCompleted: () {
        if (failedAssets.isNotEmpty) {
          onRetry?.call(
            'Some assets failed: ${failedAssets.length} / ${assets.length}',
            failedAssets,
          );
        } else {
          onAllCompleted?.call('All assets downloaded successfully');
        }
      },
    );
  }
}