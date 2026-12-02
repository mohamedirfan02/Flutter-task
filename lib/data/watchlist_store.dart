import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class WatchlistStore {
  Future<Set<String>> read();
  Future<void> write(Set<String> ids);
}

class LocalMarketStore implements WatchlistStore {
  LocalMarketStore(this._box);
  final Box<dynamic>? _box;
  final Map<String, Object> _session = {};
  static const _watchlist = 'watchlist';
  static const _theme = 'appearance';

  bool get persistent => _box != null;
  String? get theme => _get(_theme) as String?;

  Object? _get(String key) => _box?.get(key) ?? _session[key];

  Future<void> _put(String key, Object value) async {
    await _box?.put(key, value);
    _session[key] = value;
  }

  Future<void> saveTheme(String value) => _put(_theme, value);

  @override
  Future<Set<String>> read() async {
    final stored = _get(_watchlist);
    if (stored is List) return stored.whereType<String>().toSet();
    final prefs = await SharedPreferences.getInstance();
    final old = prefs.getStringList('market_lens_watchlist') ?? [];
    await write(old.toSet());
    return old.toSet();
  }

  @override
  Future<void> write(Set<String> ids) => _put(_watchlist, ids.toList());
}
