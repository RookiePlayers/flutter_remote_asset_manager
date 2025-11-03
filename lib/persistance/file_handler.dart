import 'dart:convert';
import 'dart:io';
import 'package:asset_manager/models/iserializable.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

enum FileExistenceFilter {
  onlyExisting,
  onlyNonExisting,
  both,
}

class FileHandler {
  // Singleton
  FileHandler._privateConstructor();
  static final FileHandler instance = FileHandler._privateConstructor();

  static File? _file;
  static String fileName = 'user_data.txt';
  static Map<String, String> cachedLoadedData = {};

  // Get the JSON cache file
  Future<File> get file async {
    if (_file != null) return _file!;
    _file = await _initFile();
    return _file!;
  }

  Future<File> _initFile() async {
    final directory = await getApplicationDocumentsDirectory();
    final path = p.join(directory.path, fileName);
    return File(path);
  }

  // Write or update an entry
  Future<void> writeData({
    ISerializable? data,
    required String key,
  }) async {
    final fl = await file;

    if (data != null) {
      cachedLoadedData[key] = jsonEncode(data.toJson());
    }
    await fl.writeAsString(jsonEncode(cachedLoadedData));
  }

  // Read a specific record
  Future<ISerializable?> readData(
    String key,
    ISerializable? serializableObject,
  ) async {
    try {
      if (cachedLoadedData.isEmpty) {
        final fl = await file;
        if (await fl.exists()) {
          final content = await fl.readAsString();
          if (content.isNotEmpty) {
            cachedLoadedData =
                Map<String, String>.from(jsonDecode(content));
          }
        }
      }

      if (serializableObject != null && cachedLoadedData[key] != null) {
        return serializableObject.fromJson(
          jsonDecode(cachedLoadedData[key]!) as Map<String, dynamic>,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> updateData({
    required String key,
    required ISerializable updatedData,
  }) async {
    await readData(key, updatedData);
    return writeData(data: updatedData, key: key);
  }

  Future<void> deleteData(String key) async {
    cachedLoadedData.remove(key);
    await _saveAll();
  }

  Future<void> _saveAll() async {
    final fl = await file;
    await fl.writeAsString(jsonEncode(cachedLoadedData));
  }

  /// Checks for existence of files in local storage
  Future<List<String>> checkFilesExist({
    required List<String> filePaths,
    String assetPath = 'assets',
    FileExistenceFilter filter = FileExistenceFilter.both,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final basePath = dir.path;

    final results = await Future.wait(
      filePaths.map((path) async {
        final fullPath = p.join(basePath, assetPath, path);
        final exists = await File(fullPath).exists();
        return (path, exists);
      }),
    );

    switch (filter) {
      case FileExistenceFilter.onlyExisting:
        return results.where((e) => e.$2).map((e) => e.$1).toList();
      case FileExistenceFilter.onlyNonExisting:
        return results.where((e) => !e.$2).map((e) => e.$1).toList();
      case FileExistenceFilter.both:
        return filePaths;
    }
  }
}