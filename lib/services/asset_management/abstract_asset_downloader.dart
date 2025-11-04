import 'package:flutter_remote_asset_manager/persistance/file_handler.dart';
import 'package:flutter_remote_asset_manager/persistance/local_storage.dart';
import 'package:flutter_remote_asset_manager/register/asset_register.dart';
import 'package:flutter_remote_asset_manager/services/asset_management/app_asset.dart';
import 'package:flutter_remote_asset_manager/services/asset_management/asset_loader.dart';
import 'package:flutter_remote_asset_manager/utils/logger.dart';
import 'package:path_provider/path_provider.dart';

/// ---------------------------------------------------------------------------
/// AbstractAssetDownloader
/// ---------------------------------------------------------------------------
///
/// Base class that defines a common workflow for asset downloaders:
///   1. Preparing and validating asset data against local cache.
///   2. Handling missing or corrupted files.
///   3. Download orchestration lifecycle: before, during, after.
///   4. Tracking overall progress and caching completed assets.
///
/// Subclasses (like [AssetManagerDownloader]) should override [downloadAssets]
/// to implement their specific download mechanism.
///
class AbstractAssetDownloader {
  /// Number of successfully completed downloads.
  int completed = 0;

  /// Total number of bytes downloaded across all assets.
  num totalBytesDownloaded = 0;

  /// Overall progress ratio (0.0–1.0) of all downloads.
  double overallProgress = 0.0;

  /// List of assets that failed to download.
  List<AppAsset> failedAssets = [];

  /// List of assets scheduled for download.
  List<AppAsset> assets = [];

  /// Global path where assets are stored (inside app documents directory).
  String globalAssetPath;

  /// Optional callback fired before assets start downloading.
  Future<void> Function()? onBeforeAssetsDownloaded;

  /// Compute total bytes to download from the assets list.
  num get totalBytesToDownload =>
      assets.map((a) => (a.totalSize ?? 0)).fold<num>(0, (sum, n) => sum + n);

  AbstractAssetDownloader({
    this.globalAssetPath = '',
    this.onBeforeAssetsDownloaded,
  });

  /// -------------------------------------------------------------------------
  /// downloadAssets (abstract)
  /// -------------------------------------------------------------------------
  ///
  /// Defines the main asset download routine.
  /// Subclasses **must** override this method to provide concrete logic.
  ///
  /// Callbacks:
  /// - [onProgress] – Fired for each file's incremental download update.
  /// - [onFileCompleted] – Fired when a file is successfully downloaded.
  /// - [onFileFailed] – Fired when a file download fails.
  /// - [onAllCompleted] – Fired when all downloads are finished.
  /// - [onOverallProgress] – Fired to update aggregated overall progress.
  /// - [onRetry] – Fired when some downloads failed and a retry may occur.
  ///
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
    return Future.error(
      "This method should be overridden by the implementing class",
    );
  }

  /// -------------------------------------------------------------------------
  /// prepareAssets
  /// -------------------------------------------------------------------------
  ///
  /// Validates and synchronizes cached assets in the local database with
  /// actual files on disk. Ensures that:
  ///   - Missing or deleted files are removed from the local DB.
  ///   - Existing but unlogged files are added.
  ///
  /// Returns a map of valid [AppAsset]s keyed by their [id].
  ///
  Future<Map<String, AppAsset>> prepareAssets(List<AppAsset> allAvailableAssets) async {
    final dir = await getApplicationDocumentsDirectory();
    globalAssetPath = "${dir.path}/$globalAssetPath/";

    // Retrieve all previously logged assets from local DB
    final loggedAssets = (await LocalStorage().getItems(tableName: globalAssetPath))
        .map((item) => AppAsset.fromJson(item))
        .toList();

    final loggedPaths = loggedAssets.map((a) => a.path).toSet();
    Logger.highlight("Loaded ${loggedAssets.length} logged assets from DB");

    // Identify logged assets whose files no longer exist
    final nonExistingPaths = await FileHandler.instance.checkFilesExist(
      filter: FileExistenceFilter.onlyNonExisting,
      filePaths: loggedPaths.toList(),
    );

    // Keep only valid logged assets
    final validLoggedAssets = loggedAssets
        .where((asset) => !nonExistingPaths.contains(asset.path))
        .toList();
    Logger.info("Valid logged assets after existence check: ${validLoggedAssets.length}");

    // Map all available assets for quick lookup
    final availableAssetsMap = {for (var asset in allAvailableAssets) asset.path: asset};
    final availablePaths = availableAssetsMap.keys.toSet();

    // Identify new assets that exist on disk but not yet logged
    final unloggedPaths = availablePaths.difference(loggedPaths);
    final existingUnloggedPaths = await FileHandler.instance.checkFilesExist(
      filter: FileExistenceFilter.onlyExisting,
      filePaths: unloggedPaths.toList(),
    );

    // Convert these paths back to AppAsset objects
    final newlyFoundAssets = existingUnloggedPaths
        .map((path) => availableAssetsMap[path])
        .whereType<AppAsset>()
        .toList();

    // Combine valid logged + newly found assets
    final finalAssets = [...validLoggedAssets, ...newlyFoundAssets];

    // Resync final asset list back into local DB
    await LocalStorage().deleteItemList(tableName: globalAssetPath, ids: []);
    await LocalStorage().insertItemList(
      tableName: globalAssetPath,
      items: finalAssets.map((e) => e.toJson()).toList(),
    );

    Logger.info("Assets synced to DB: ${finalAssets.length}");
    return {for (var asset in finalAssets) asset.id: asset};
  }

  /// -------------------------------------------------------------------------
  /// isRequiredAssetsDownloaded
  /// -------------------------------------------------------------------------
  ///
  /// Checks if all required assets registered in [AssetRegister] exist locally.
  /// Logs missing assets and returns `true` if all are present, otherwise `false`.
  ///
  Future<bool> isRequiredAssetsDownloaded() async {
    final missingPaths = await FileHandler.instance.checkFilesExist(
      filter: FileExistenceFilter.onlyNonExisting,
      filePaths: AssetRegister.instance.values,
    );

    Logger.test(
      "Required assets check: ${missingPaths.isEmpty ? 'all present' : '${missingPaths.length} missing'}",
    );

    if (missingPaths.isNotEmpty) Logger.info(missingPaths);
    return missingPaths.isEmpty;
  }

  /// -------------------------------------------------------------------------
  /// getAssetsToDownload
  /// -------------------------------------------------------------------------
  ///
  /// Determines which assets need to be downloaded by comparing available
  /// [assets] with those already cached locally.
  ///
  /// Calls [onBeforeAssetsDownloaded] before execution if defined.
  ///
  /// Returns a list of [AppAsset]s that still need downloading.
  ///
  Future<List<AppAsset>> getAssetsToDownload(List<AppAsset> assets) async {
    await onBeforeAssetsDownloaded?.call();

    final preparedAssets = await prepareAssets(assets);
    final assetsToDownload =
        assets.where((asset) => !preparedAssets.containsKey(asset.id)).toList();

    Logger.info("Assets to download: ${assetsToDownload.length} / ${assets.length}");
    this.assets = assetsToDownload;
    return assetsToDownload;
  }

  /// -------------------------------------------------------------------------
  /// cacheDownloadedAsset
  /// -------------------------------------------------------------------------
  ///
  /// Persists metadata of a downloaded [asset] into local DB so it can be
  /// recognized as cached in future syncs.
  ///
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

/// ---------------------------------------------------------------------------
/// AssetManagerDownloader
/// ---------------------------------------------------------------------------
///
/// Concrete implementation of [AbstractAssetDownloader].
/// Handles the full asset download pipeline using [AssetLoader].
///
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
    // Step 1: Determine assets that still need to be downloaded
    assets = await getAssetsToDownload(appAssets ?? []);

    // Step 2: Register these assets globally for lookup
    AssetRegister.instance.autoRegisterUsingAppAsset(assets);

    // Step 3: Begin download sequence via AssetLoader
    await AssetLoader.downloadAssetList(
      assets: assets,
      retryAttempts: retryAttempts,

      // Called for each incremental file progress update
      onFileProgress: (asset, progress) {
        onProgress?.call(progress, asset, 'Downloading ${asset.path}');
      },

      // Called when a file finishes downloading successfully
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

      // Called when a file fails to download
      onFileFailed: (asset, error) {
        failedAssets.add(asset);
        onFileFailed?.call(asset, error);
      },

      // Called periodically to report overall progress
      onOverallProgress: (done, total) {
        onOverallProgress?.call("Overall progress: done $done of total $total");
      },

      // Called when all downloads have finished (successfully or not)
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