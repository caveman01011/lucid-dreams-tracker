# lucid-dreams-tracker
Mobile app for tracking your dreams and training dream recall for lucid dreaming.

Everything is stored on the device: the SQLite database and voice notes live in
app-private local storage. There is no account, no server and no cloud database.

## Docs
- [Product spec](docs/SPEC.md): what the app does and the rules it follows
- [Technical blueprint](docs/TECHNICAL_BLUEPRINT.md): how it's built in Flutter, stored, tested and released
- [Design system](docs/DESIGN_SYSTEM.md): colors, type, components, widget visuals
- [Dreams JSON format](docs/BACKUP_FORMAT.md): the open export/backup format
- [Widgets](docs/WIDGETS.md): home-screen widget setup (one Xcode step on iOS) and testing
- [Release checklist](docs/RELEASE.md): signing, store listing, privacy answers, TestFlight and Play internal

## Develop

Requires Flutter stable (3.50 or newer).

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # drift code (also committed)
flutter run
flutter test
```

Design tokens in `lib/core/theme/tokens.dart` are generated from
`docs/design/tokens.json`:

```sh
python3 tool/gen_tokens.py docs/design/tokens.json > lib/core/theme/tokens.dart
dart format lib/core/theme/tokens.dart
```

### Fonts

The app ships the OFL release fonts (Fredoka, Bagel Fat One, Sacramento,
DM Mono) from `assets/fonts/ofl/`. The owner's personal-use design fonts are
never committed. For a personal build, drop them into `assets/fonts/private/`,
declare them in a local pubspec font block, and run with
`--dart-define=PRIVATE_FONTS=true`.

## Project layout

```
lib/
  app/        MaterialApp, go_router routes, deep links
  core/       theme (tokens → ThemeData), media paths, date utils
  data/       drift database, tables, repositories
  features/   capture, journal, settings, ...
  models/     enums and value types
```
