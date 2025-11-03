
// class BackgroundTaskManager extends AbstractAssetDownloader {
//   @override
//   Future<void> downloadAssets(
//     List<AppAsset>? appAssets, {
//     void Function(double progress, AppAsset? asset, String? statusMsg)?
//         onProgress,
//     void Function(AppAsset asset, String? statusMsg)? onFileCompleted,
//     void Function(AppAsset asset, String? error)? onFileFailed,
//     void Function(String statusMsg)? onAllCompleted,
//     void Function(String statusMsg)? onOverallProgress,
//     void Function(String statusMsg, List<AppAsset> failedAssets)? onRetry,
//     int retryAttempts = 3,
//   }) async {
//     // Implement background task logic here
//     FileDownloader().configureNotification(
//         running: TaskNotification('Downloading', 'file: {filename}'),
//         complete: TaskNotification('Download finished', 'file: {filename}'),
//         progressBar: true);
//     List<DownloadTask> tasks = [];
//     for (final AppAsset asset in appAssets ?? []) {
//       tasks.add(DownloadTask(
//         url: asset.url,
//         taskId: asset.path,
//         updates: Updates.statusAndProgress,
//         directory: Statics.assetPath,
//         filename: asset.path.split('/').last,
//         requiresWiFi: false,
//         headers: {
//           'Authorization': 'Bearer ${APIKeys.kazamServerApiKey}',
//         },
//       ));
//     }

//     await FileDownloader().downloadBatch(
//       tasks,
//       taskProgressCallback: (update) {
//         final progress = update.progress;
//         final task = update.task;
//         if (appAssets == null) return;
//         final asset = appAssets.firstWhere((a) => a.path == task.filename);
//         onProgress?.call(progress, asset, 'Dowloading ${asset.path}');
//       },
//       taskStatusCallback: (update) {
//         final task = update.task;
//         if (appAssets == null) return;
//         final asset = appAssets.firstWhere((a) => a.path == task.filename);

//         switch (update.status) {
//           case TaskStatus.complete:
//             cacheDownloadedAsset(asset);
//             completed += 1;
//             totalBytesDownloaded += (asset.totalSize ?? 0).toInt();
//             overallProgress = totalBytesDownloaded / totalBytesToDownload;
//             onOverallProgress?.call(
//               "Overall progress: done $completed of total ${appAssets.length}",
//             );
//             onFileCompleted?.call(asset, 'Downloaded ${asset.path}');
//             if (completed == appAssets.length) {
//               if (failedAssets.isNotEmpty) {
//                 onRetry?.call(
//                   'Some assets failed to download: ${failedAssets.length} out of ${appAssets.length}',
//                   failedAssets,
//                 );
//               } else {
//                 onAllCompleted?.call('All content downloaded successfully');
//               }
//             }
//             break;
//           case TaskStatus.failed:
//             failedAssets.add(asset);
//             onFileFailed?.call(asset, 'Failed to download ${asset.path}');
//             break;

//           default:
//             break;
//         }
//       },
//     );
//   }
// }
