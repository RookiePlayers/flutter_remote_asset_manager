import 'package:json_annotation/json_annotation.dart';
part 'app_asset.g.dart';

/// Model representing an application asset
/// [path] is the local path where the asset will be stored. think of it as relative path from app document directory
/// [url] is the remote url from where the asset will be downloaded
/// [expectedHash] is the optional md5 hash to verify the integrity of the downloaded asset
/// [totalSize] is the optional total size of the asset in bytes
/// [downloadUrl] is an optional url to download the asset from if different from [url]
/// [id] is a unique identifier for the asset
@JsonSerializable(anyMap: true, explicitToJson: true)
class AppAsset {
  String id;
  String path;
  String url;
  String? name;
  String? downloadUrl;
  String? expectedHash;
  num? totalSize;

  AppAsset(
      {required this.id,
      required this.path,
      required this.url,
      this.name,
      this.totalSize,
      this.downloadUrl,
      this.expectedHash});

  factory AppAsset.fromJson(Map<String, dynamic> json) =>
      _$AppAssetFromJson(json);

  Map<String, dynamic> toJson() => _$AppAssetToJson(this);

  @override
  String toString() {
    return 'AppAsset(id: $id, path: $path, url: $url, totalSize: $totalSize)';
  }
}
