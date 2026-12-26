# Block Craft: Paper Puzzle

Offline block puzzle for Android. Godot 4.8 (standard, GDScript), Compatibility renderer.

- `scripts/core/` game logic, no scene dependencies (testable headless)
- `scripts/services/` ads, store, save
- `scripts/ui/` and `scenes/` screens
- `data/` pieces, config, levels; `data/levels_override/` hand-tuned levels
- `tests/` headless tests; `tools/` command-line tools
- `translations/` Arabic and English

Keystores, passwords and real ad IDs must never be committed.

## Commands

- Tests: `godot --headless -s tests/run_tests.gd`
- Test APK: `tools/build_android.sh test`
- Google Play AAB: `tools/build_android.sh store`
- Icons and store pictures: `tools/store_art.gd`; reminder library: `tools/build_reminder.sh`

Publishing guide (Arabic): `docs/publishing_ar.md`. Third-party plugins: Poing Studios AdMob and
Godot Google Play Billing, both MIT, in `addons/`.
