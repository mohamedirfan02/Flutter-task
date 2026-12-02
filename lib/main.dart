import 'dart:async';

// liquid_pull_to_refresh uses the original Flutter Material localization type.
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
as legacy
    show DefaultMaterialLocalizations;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'data/app_logger.dart';
import 'data/market_repository.dart';
import 'data/watchlist_store.dart';
import 'domain/market.dart';
import 'presentation/market_screen.dart';
import 'presentation/market_state.dart';
import 'presentation/splash_screen.dart';
import 'presentation/welcome_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MarketLens(
      repository: BinanceMarketRepository(),
      storage: _openStorage(),
    ),
  );
}

Future<LocalMarketStore> _openStorage() async {
  try {
    await Hive.initFlutter();
    return LocalMarketStore(await Hive.openBox<dynamic>('market_lens'));
  } catch (_) {
    AppLogger.warning('Local storage unavailable; using a session store');
    return LocalMarketStore(null);
  }
}

class MarketLens extends StatefulWidget {
  const MarketLens({
    super.key,
    required this.repository,
    required this.storage,
    this.splashDuration = const Duration(seconds: 2),
  });

  final MarketRepository repository;
  final Future<LocalMarketStore> storage;
  final Duration splashDuration;

  @override
  State<MarketLens> createState() => _MarketLensState();
}

class _MarketLensState extends State<MarketLens> {
  LocalMarketStore? _store;
  ThemeMode? _mode;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialize());
    });
  }

  Future<void> _initialize() async {
    final delay = Future<void>.delayed(widget.splashDuration);
    var store = LocalMarketStore(null);
    ThemeMode? mode;

    try {
      final loaded = await widget.storage.timeout(
        const Duration(seconds: 5),
      );

      mode = switch (loaded.theme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => null,
      };

      store = loaded;
    } catch (_) {
      AppLogger.warning(
        'Storage startup could not finish; using a session store',
      );
    }

    await delay;
    if (!mounted) return;

    setState(() {
      _store = store;
      _mode = mode;
    });
  }

  Future<void> _select(ThemeMode next) async {
    final store = _store;
    if (store == null || next == _mode) return;

    setState(() => _mode = next);

    try {
      await store.saveTheme(next.name);
    } catch (_) {
      AppLogger.warning('Appearance could not be saved');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = _store;
    final mode = _mode;

    return ChangeNotifierProvider<MarketState>(
      lazy: true,
      create: (_) => MarketState(widget.repository, _store!)..initialize(),
      child: MaterialApp(
        title: 'Market Lens',
        localizationsDelegates: const [
          legacy.DefaultMaterialLocalizations.delegate,
        ],
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode ?? ThemeMode.system,
        home: store == null
            ? const SplashScreen()
            : mode == null
            ? ThemeWelcome(onSelect: _select)
            : MarketScreen(
          mode: mode,
          onThemeChanged: _select,
          temporaryStorage: !store.persistent,
        ),
      ),
    );
  }
}