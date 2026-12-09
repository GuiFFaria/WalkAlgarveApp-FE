# AGENTS.md — WalkAlgarveApp-FE

## Purpose

Repo-specific facts for this Flutter app: map, entry points, run/test commands, and
notable patterns. Cross-repo Flutter/Dart conventions live in the
[`WalkAlgarveApp`](https://github.com/GuiFFaria/WalkAlgarveApp) mono-repo's
`standards/tech/flutter-dart.md` (composed into its `flutter-frontend` stack alongside
`standards/testing.md` and `standards/code-comments.md`) — this file holds only what's
true of this repo specifically, not shared rules.

## Map

```
lib/
├── main.dart              # entry point, MultiProvider setup
├── data/                   # API stores, repositories (auth_api, trails_repository, zones_repository) and local caches
├── models/                  # pure domain logic (achievements, badge unlocks, weekly summary)
├── services/                 # api_client (base URL, timeout, auth headers), authorized requests, connectivity, logging, notifications, offline tiles
├── utils/                     # stateless helpers (formatting, routes, translations, trail/zone accessors)
├── views/
│   ├── context/            # app-wide ChangeNotifier state (auth_provider, locale_provider)
│   ├── screens/             # one folder per screen, with its screen-only widgets
│   ├── components/          # reusable widgets, one folder per component
│   └── theme/                # app theme
└── l10n/                      # ARB localization source files (en, pt)
```

`documentation/` — one markdown file per feature area (auth, zones, trails, the
interactive map, POIs, profile, offline support, i18n, UI components, state management,
API integration), plus `features.md` / `possible_features.md` / `12_todo_features.md` for
roadmap notes.

## Entry points

- App: `lib/main.dart`.
- Platform shells under `android/`, `ios/`, `linux/`, `macos/`, `windows/`, `web/` are
  generated Flutter scaffolding — rarely touched directly.

## Run / test

```bash
flutter pub get
flutter run
flutter test
flutter gen-l10n              # after editing lib/l10n/*.arb
flutter build apk --release
flutter build ios --release
```

## Notable patterns

- `API_BASE_URL` is read from `.env` via `flutter_dotenv`, and `.env` is bundled as a
  Flutter asset (`pubspec.yaml` → `flutter.assets: - .env`) rather than injected at build
  time — a real `.env` file (gitignored, copy from `.env.example`) must exist locally
  before `flutter run` or `flutter test` will work, not just an exported shell variable.

## Approved deviations

- **403 is not a sign-out.** `standards/tech/flutter-dart.md` routes 401 and 403 to
  sign-out. Here only a rejected token renewal does: `AuthProvider` signs out and `main.dart`
  opens login, once no walk or completion screen holds it (`holdExpiry`). Screens keep their
  `session_expired` message for a refused call that did not end the session, and for the time
  sign-out is held.
- **Offline maps state is a singleton.** `standards/tech/flutter-dart.md` puts app-wide
  state in a `provider` `ChangeNotifier`. `OfflineMaps` (`views/context/offline_maps.dart`)
  is a `ChangeNotifier` read through `OfflineMaps.instance` and `ListenableBuilder`, so the
  screens that use it need no provider above them.
