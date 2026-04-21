# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Flutter app for two friends (Leandro + Rafael) to coordinate whose turn it is to use a jointly-owned gaming racing wheel. Targets **Windows desktop** and **Android only** — no iOS, macOS, Linux or web support is intended. UI strings are **pt-BR**; code, commit messages and this doc are English.

## Commands

```bash
flutter pub get                       # after pulling or editing pubspec.yaml
flutter analyze                       # lint (flutter_lints); warnings-only is the current baseline
flutter run -d windows                # desktop — first build ~5 min (compiles C++ runner + libcurl)
flutter run -d android                # connected device or emulator
flutter test test/path/to_test.dart   # single test file
flutter test --plain-name "merges"    # single test by name
flutter build windows --release       # → build/windows/x64/runner/Release/
flutter build apk --release --split-per-abi
```

When modifying `pubspec.yaml`, remember `intl` is pinned transitively by `flutter_localizations` (currently `^0.20.2`) — do not downgrade.

## Architecture

### Slot-based block model (`lib/models/block.dart`)

Every `Block` stores two integers — `startSlot` and `endSlot` — where `slot = daysSinceAnchor * 2 + (afternoon ? 1 : 0)` and the anchor is `DateTime.utc(2000, 1, 1)`. This is the load-bearing invariant of the app: all adjacency, merging, shifting and rendering logic is integer math over slots. Date arithmetic never participates in merge logic, so DST and month boundaries are non-issues.

- `canMergeWith(other)` — same owner AND slot ranges touch or overlap (`other.startSlot <= endSlot + 1` in either direction).
- `mergeWith(other)` — unions the slot ranges.
- `shiftedBy(deltaSlots)` — used by drag-and-drop: dropping a block on a day `N` days away shifts by `deltaDays * 2` slots, preserving half-day granularity.
- Factories: `Block.fullDay`, `Block.halfDay(date, afternoon)`, `Block.range(start, end)`.

If you change the slot encoding, you must migrate the persisted JSON (key `blocks.v1` in `StorageKeys`) — bump the version suffix rather than silently reinterpret existing data.

### Auto-merge in the controller (`lib/providers.dart`)

`BlocksController.save()` runs an iterative pass after every upsert: any existing block that `canMergeWith` the incoming one gets folded in and deleted, repeating until the set stabilises. **UI code should always call `save()` and never hand-merge.** This is why the widgets can freely create tiny half-day blocks without worrying about fragmentation.

### Dual repository with compile-time flag

`lib/data/block_repository.dart` and `friend_repository.dart` each define an abstract interface with a `LocalBlockRepository` (shared_preferences JSON) and a `FirestoreBlockRepository` (path: `rooms/{roomCode}/blocks/{id}`). The factory reads `kUseFirestore` from `lib/core/config.dart` — flipping that flag to `true` is the **only** app-side change needed to switch modes (Firebase setup lives in `firebase_options.dart`, which is a throwing stub until `flutterfire configure` runs).

The `FriendRepository` has `seedIfEmpty(defaults)` so the two default friends are installed once and never duplicated on subsequent launches.

### Screens adapt at 720px

`CalendarScreen` uses a 720px breakpoint to decide between a stacked mobile layout and a desktop layout with a 280px side panel. The breakpoint matches `minimumSize` on the Windows window (`main.dart`) — do not lower it without testing both branches.

### Windows-specific bootstrap

`main.dart` calls `window_manager` **only** when `Platform.isWindows` (guarded to avoid pulling desktop-only code paths on Android). `SharedPreferences` is loaded eagerly in `main()` and injected via `ProviderScope` override, so repositories are synchronous at every call site.

## Conventions

- **No codegen** for Riverpod — use plain `Notifier` / `AsyncNotifier` classes, no `@riverpod` annotations. Keeps `flutter pub get` fast and avoids a build_runner step.
- **UI strings are pt-BR inline** (no ARB files yet — intentional scope cap given two users). If a third locale becomes needed, introduce `flutter_localizations`-driven ARBs rather than adding another hardcoded language.
- **Commit style**: imperative, capitalized, no conventional-commits prefix. Match existing `git log` voice.
- **Do not run `flutter create` again** — it will try to overwrite `pubspec.yaml` and `lib/main.dart`. Regenerating platform files should be done surgically (e.g. `flutter create --platforms=windows,android .` only after backing up the files it touches).
