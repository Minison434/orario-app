/// Where the "already bought" marks live: on this device, or shared in a
/// family group. A mark is the key of a list line (see `itemKey`).
abstract class CheckedStore {
  /// The marked keys now, then again whenever they change elsewhere.
  Stream<Set<String>> watch();

  /// Marks or unmarks one line.
  Future<void> setChecked(String key, bool checked);
}
