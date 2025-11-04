import 'package:flutter_remote_asset_manager/flutter_remote_asset_manager.dart';

class AssetRegister {
  AssetRegister._internal();

  static final AssetRegister _instance = AssetRegister._internal();

  factory AssetRegister() => _instance;

  static AssetRegister get instance => _instance;

  final Map<String, String> _assets = {};

  /// Registers a single asset path.
  void register(String name, String path) {
    _assets[name] = path;
  }

  /// Registers multiple asset paths at once.
  void registerAll(Map<String, String> assets) {
    _assets.addAll(assets);
  }

  void autoRegisterUsingAppAsset(List<AppAsset> appAssets) {
    for (var asset in appAssets) {
      final pathRegex = RegExp(r'([^/]+)\.\w+$');
      final retrievedNameFromPath = pathRegex.firstMatch(asset.path)?.group(0) ?? asset.id;
      register(asset.name ?? retrievedNameFromPath, asset.path);
    }
  }

  /// Returns all registered asset paths as a list.
  List<String> get values => _assets.values.toList();

  /// Returns all registered asset names.
  List<String> get names => _assets.keys.toList();

  /// Returns all registered asset paths.
  Map<String, String> get all => Map.from(_assets);

  /// Checks if an asset is registered.
  bool isRegistered(String path) => _assets.containsValue(path);

  /// Retrieves the path of a registered asset by its name.
  String? getPath(String name) => _assets[name];

  /// Clears all registered assets.
  void clear() {
    _assets.clear();
  }
}
