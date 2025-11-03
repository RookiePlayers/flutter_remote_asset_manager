class AssetRegister {
  AssetRegister._internal();

  static final AssetRegister _instance = AssetRegister._internal();

  factory AssetRegister() => _instance;

  static AssetRegister get instance => _instance;

  final Set<String> _assets = {};

  /// Registers a single asset path.
  void register(String path) {
    _assets.add(path);
  }

  /// Registers multiple asset paths at once.
  void registerAll(Iterable<String> paths) {
    _assets.addAll(paths);
  }

  /// Returns all registered asset paths as a list.
  List<String> get all => _assets.toList();

  /// Checks if an asset is registered.
  bool isRegistered(String path) => _assets.contains(path);

  /// Clears all registered assets.
  void clear() {
    _assets.clear();
  }
}
