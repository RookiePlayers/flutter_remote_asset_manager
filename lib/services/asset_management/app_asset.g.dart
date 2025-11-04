// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_asset.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppAsset _$AppAssetFromJson(Map json) => AppAsset(
      id: json['id'] as String,
      path: json['path'] as String,
      url: json['url'] as String,
      name: json['name'] as String?,
      totalSize: json['totalSize'] as num?,
      downloadUrl: json['downloadUrl'] as String?,
      expectedHash: json['expectedHash'] as String?,
    );

Map<String, dynamic> _$AppAssetToJson(AppAsset instance) => <String, dynamic>{
      'id': instance.id,
      'path': instance.path,
      'url': instance.url,
      'name': instance.name,
      'downloadUrl': instance.downloadUrl,
      'expectedHash': instance.expectedHash,
      'totalSize': instance.totalSize,
    };
