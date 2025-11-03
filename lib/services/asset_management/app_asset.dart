import 'package:json_annotation/json_annotation.dart';
part 'app_asset.g.dart';
@JsonSerializable(anyMap: true, explicitToJson: true)
class AppAsset {
  String id;
  String path;
  String url;
  String? downloadUrl;
  String? expectedHash;
  num? totalSize;

  AppAsset({ required this.id,required this.path, required this.url, this.totalSize, this.downloadUrl, this.expectedHash });

  factory AppAsset.fromJson(Map<String, dynamic> json) =>
      _$AppAssetFromJson(json);

  Map<String, dynamic> toJson() => _$AppAssetToJson(this);

  @override
  String toString() {
    return 'AppAsset(id: $id, path: $path, url: $url, totalSize: $totalSize)';
  }
}
