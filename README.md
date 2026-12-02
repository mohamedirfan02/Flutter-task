# Market Lens

A Flutter research app for 12 tracked Binance Spot pairs. Prices, 24-hour change, and exchange trading volume are labelled in **USDT**. Market capitalization from CoinLore is labelled in **USD**. CoinLore can leave a field unavailable, shown as a dash in the app.

## Run the app

Use Flutter 3.50.1, the toolchain used to validate this source. In the extracted `market_lens` folder, run:

```sh
flutter pub get
flutter run -d chrome
```

For Android, start your emulator or connect a device, run `flutter devices`, then use that device ID instead of `chrome`. iOS builds require macOS and Xcode.

Choose **Light** or **Dark** on the first launch. Use **Appearance** in the app bar to change it. The app connects to the public data feeds directly. A Python server, Binance account and API key are unnecessary.

## Walkthrough

1. Open **Markets** and wait for the **Live** badge. Swipe the market overview cards on a narrow screen. Search for a coin, choose a direction filter, or sort by volume, price, 24-hour change or market cap rank.
2. Open Bitcoin. Try the chart's **24H**, **7D**, **30D** and **90D** ranges. Tap or drag on the chart to inspect a candle's closing price, or use the previous and next buttons. Each historical point is positioned at the candle's start.
3. Bookmark a coin and open **Watchlist**. Preferences and bookmarks are stored in Hive on the current device. Returning users skip the theme picker.
4. Open **Statistics** to see rising and falling pairs and total exchange volume for the tracked pairs. Pull down on a tab to reload the REST snapshot.

## API and implementation

| Source | Application use |
| --- | --- |
| Binance public Spot REST `/api/v3/exchangeInfo` | Confirm listed, active spot pairs |
| Binance public Spot REST `/api/v3/ticker/24hr` | Initial snapshot and refresh |
| Binance public Spot REST `/api/v3/klines` | Interactive price history |
| Binance public Spot WebSocket `@ticker` | Stream exchange prices and 24-hour figures |
| CoinLore public REST `/api/tickers/` | Market cap, market cap rank, and circulating supply for matched assets |

- **Core configuration:** The design tokens and themes live in `lib/core/theme/app_theme.dart`. The feed origins and endpoint getters live in `lib/core/network/app_environment.dart` and `lib/core/network/app_api_endpoint_constants.dart`.
- **Architecture:** Domain models and repository contract in `lib/domain`, Dio/WebSocket and Hive adapters in `lib/data`, Provider state in `lib/presentation`, and shared UI in `lib/widgets`.
- **Resilience:** One combined WebSocket connection with bounded reconnect backoff. When it reconnects, the last available values remain visible alongside the feed status and quote timestamp. Watchlist and appearance survive app restarts when storage is available.
- **Security:** Fixed public market-data hosts over HTTPS and WSS, no credential entry, no trading routes, release logging disabled, and Android cleartext traffic disabled. Hive stores only non-sensitive local preferences. AppLogger records safe request and connection metadata in debug builds.
- **Design:** Inter typography, Lucide interface icons, bundled coin logos, a compact market table, live market summary cards, and an animated splash with reduced-motion support. Native launch resources use the same brand color.
- **Icon credits:** [Lucide](https://lucide.dev/icons/) for UI icons and [Cryptocurrency Icons](https://github.com/spothq/cryptocurrency-icons) for the 12 bundled coin logos. The coin artwork license is in `assets/coins/LICENSE.md`.

[Binance public endpoints](https://developers.binance.com/en/docs/products/spot/faqs/market_data_only) · [CoinLore API](https://www.coinlore.com/cryptocurrency-data-api)

## Checks

```sh
flutter analyze
flutter test
flutter build apk
```
