# surprising-client

Flutter client for [Surprising Exchange](https://ex.tokdou.com) on iOS and Android. It talks to the [surprising-ex](https://github.com/lilaizhencn/surprising-ex) gateway over REST and WebSocket.

- Site: [tokdou.com](https://tokdou.com)
- Exchange: [ex.tokdou.com](https://ex.tokdou.com)
- API: `https://ex-api.tokdou.com`

## Related Projects

| Application | Repository | Local path when cloned alongside this project |
| --- | --- | --- |
| Exchange backend | [surprising-ex](https://github.com/lilaizhencn/surprising-ex) | `../surprising-ex/` |
| Trading web app | [surprising-ex-web](https://github.com/lilaizhencn/surprising-ex-web) | `../surprising-ex-web/` |
| Admin console | [surprising-admin-web](https://github.com/lilaizhencn/surprising-admin-web) | `../surprising-admin-web/` |

## Scope

- Spot, USDT-margined and coin-margined perpetuals, USDT-margined and coin-margined delivery, and options. A product with no instruments keeps its page and shows an empty state.
- Markets: list, native candlestick (`kline_chart` 1.0.2), L2 book, and recent trades. WebView remains for KYC and similar pages.
- Trading: place, cancel, amend, market close, TP/SL, conditional orders, and algo orders (TWAP, iceberg).
- Account: balances, transfers, deposits, withdrawals, positions, risk, and liquidation history.
- Sign-in with email, phone, TOTP, Google, or Telegram, plus biometric unlock.
- Affiliate invites, C2C, KYC, announcements, and legal agreements.
- Twelve UI languages, including RTL, and six themes.

Amounts stay as integers with the instrument scale. A missing amount or scale is shown as unavailable.

## Layout

| Owner | Role |
| --- | --- |
| `app.dart`, `AppScope` | Root, navigation, and shared dependencies. Theme and language updates do not rebuild `MaterialApp` on market ticks. |
| `AppState` | Product selection, business owners, the account projection, and the single realtime connection. |
| `auth/AuthState` | Login, verification, biometric lock, and the session in secure storage. |
| `trading/TradingOrderState` | Orders, cancels, amendments, conditional and algo orders, including recovery of the original request. |
| `wallet/` | Funding account, deposits, withdrawals, and transfers. |
| `MarketDataState` | Book, trades, candles, prices, and recovery after a sequence gap. |
| `PrivateSnapshotRecovery` | First private baseline for each product. A bad snapshot is not replaced with the previous ready view. |
| `market/`, `trading/`, `account/`, `affiliate/`, `ui/` | Screens and shared UI. |

## Local backend

Start `surprising-ex` with the gateway on port `9094` and the WebSocket fanout on `9093`.

iOS simulator:

```bash
flutter run \
  --dart-define=SURPRISING_GATEWAY_URL=http://127.0.0.1:9094 \
  --dart-define=SURPRISING_WEBSOCKET_URL=ws://127.0.0.1:9093/ws/v1
```

The Android emulator reaches the host at `10.0.2.2` on the same ports.

| Define | Default |
| --- | --- |
| `SURPRISING_GATEWAY_URL` | `https://ex-api.tokdou.com` |
| `SURPRISING_WEBSOCKET_URL` | `wss://ex-api.tokdou.com/ws/v1` |
| `SURPRISING_WEB_URL` | `https://ex.tokdou.com` |
| `SURPRISING_WS_QUERY_USER_ID` | `false`. Turn on only for a local backend that accepts a user id on the socket URL. |

An explicit `--dart-define` overrides the default. Login stores one session JWT in platform secure storage and sends `Authorization: Bearer`. There is no refresh token. A `401` clears the session. Cold start and a WebSocket close `1008` recheck `GET /api/v1/auth/session`. Private sockets authenticate with a frame.

Share links use `SURPRISING_WEB_URL`. The app also accepts `surprising://affiliate?invite=...` and fills that code on registration.

## Checks

```bash
flutter analyze
flutter test
flutter build ios --debug --no-codesign
flutter build apk --debug
```

iOS native plugins link through Swift Package Manager (`flutter.config.enable-swift-package-manager`).

After editing `lib/src/i18n/catalogs`, regenerate strings. Every catalog entry and placeholder must exist in all twelve languages:

```bash
dart run tool/generate_client_messages.dart
```
