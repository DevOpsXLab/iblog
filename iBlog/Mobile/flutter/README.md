# iblog_mobile (Flutter)

The iBlog mobile app in Flutter. It has the same features as the React Native app in `Mobile/react-native` and talks to the Go microservice gateway (`Backend/microservice/golang/api-gateway`) under `/api`.

Stack: Flutter 3.47 / Dart 3.13, Riverpod 3, go_router, dio, flutter_secure_storage, shared_preferences, flutter_markdown_plus.

## Run

```bash
flutter pub get
flutter run --dart-define-from-file=config/dev.json          # iOS sim, dev backend on :8088
flutter run --dart-define-from-file=config/dev.android.json  # Android emulator (10.0.2.2)
flutter run --dart-define=API_URL=http://<LAN-IP>:8088       # physical device
flutter analyze
flutter test                                                 # unit, widget, flow and layout tests (fake API)
flutter test integration_api --dart-define-from-file=config/dev.json \
  --dart-define=ADMIN_PASSWORD=<dev admin password>          # e2e against the running backend + Mailpit
```

VS Code launch configs for all three are in `.vscode/launch.json`. The endpoint list is in [docs/API.md](docs/API.md).

The e2e suite reuses two fixed accounts (`e2e_writer`, `e2e_reader`) because signup is rate limited per IP. It reads verification codes from Mailpit (`MAILPIT_URL`, default `http://localhost:8025`).

### Build-time configuration (`--dart-define`)

| Key | Default | Purpose |
|---|---|---|
| `API_URL` | `http://localhost:8080` (Android: `http://10.0.2.2:8080`) | Gateway origin, without `/api` |
| `WEB_URL` | the API origin | Public web origin. Used for share links, in-app link routing and the Turnstile hostname |
| `TURNSTILE_SITE_KEY` | empty | Turnstile key for sign-up. If unset, the app uses `captcha_site_key` from `GET /api/config`. If both are empty, no captcha is shown |
| `LOCAL_DRAFTS` | `1` | Set to `0` to turn off crash-safe local copies of unsaved stories |

Release builds need HTTPS. Plain HTTP is allowed only in Android debug builds (`src/debug/AndroidManifest.xml`) and for local networking on iOS.

## Layout

```
lib/
  main.dart            loads prefs + token, starts ProviderScope
  app/                 MaterialApp, routes (go_router), bottom tabs
  shared/              env, http client, i18n (uz/ru/en), theme, widgets, analytics, legal
  contexts/
    identity/          sign in, 2FA sign in, sign up, session
    account/           password, 2FA setup, sessions, blocks/mutes/hidden, email flows
    reading/           feeds, article, profile, search, tags
    engagement/        claps, responses, bookmarks, reports, notifications (SSE)
    collections/       reading lists, series, highlights, publications
    publishing/        editor, local drafts, revisions, stories, stats
    preferences/       reading palette, typeface, size, bionic, focus
  each context: domain/ (pure rules), infrastructure/ (HTTP + providers), application/, ui/
```

Domain rules are ported one to one from the RN app (`src/contexts/*/domain`) and covered in `test/domain_test.dart`. The HTTP client works the same way as the RN one: bearer auth, `Accept-Language`, RFC 9457 errors, and one shared `/auth/refresh` with a retry on 401. It is tested in `test/http_client_test.dart`.

## Deep links

`iblog://` (Android intent filter, iOS `CFBundleURLTypes`) and paths like `/@user/slug`, `/p/slug`, `/tag/x`, `/lists/x`, `/series/x`, `/pub/x`, `/me/*`, `/verify-email?code=`, `/reset-password?token=`, `/unsubscribe?...` open the matching screen. Universal links / App Links (https) also need the associated-domains entitlement and the `.well-known` files on the web host. Those belong to infra, as they do for the RN app.

The i18n dictionaries (`lib/shared/i18n/*.dart`) and `assets/legal.json` were generated from the RN sources. Regenerate them when those sources change.
