# Sugar Spark 2.0

**Project website:** https://ab-132-mahi.github.io/sugar-spark-2/

A portrait-first, magical sugar-themed match-3 adventure built with Godot 4.8 for Android.

## Current playable build

The repository is configured to build an Android debug APK through GitHub Actions:

1. Open **Actions** in this repository.
2. Select the latest **Sugar Spark Android APK Build** run.
3. Download the `SugarSpark-Android-debug` artifact.

The workflow installs the Android SDK and Godot export templates, imports and validates the project, runs headless startup and gameplay-logic smoke tests, verifies portrait display/export settings and the Android package ID, exports the Android APK, and uploads the artifact. See [the release checklist](docs/RELEASE_CHECKLIST.md) before preparing a store submission. For the first real-phone pass, use the [Android device test plan](docs/DEVICE_TEST_PLAN.md).

## Implemented gameplay

- Portrait 9:16 layout with a 9×9 match board (81 larger, touch-friendly cells; collection goals scale to the board area) and a custom Sugar Spark crystal launcher icon with Android adaptive foreground/background layers.
- Tap-to-select, adjacent tap swaps and touch-swipe swaps with direction, distance and board-edge validation.
- In-level pause/resume menu that preserves the current board, score, objective and remaining moves; restart and map navigation remain available while paused.
- Match detection, cascading refills, score, moves and collection goals.
- Special Sugar: Striped, Wrapped (T/L), Rainbow, Fire, Lightning, Crystal Bomb and Magic Star.
- Special-piece swaps activate effects; swapping two specials combines their clears.
- Stone blockers, segmented gravity, blocker breaking and eight rotating authored obstacle formations for regular milestones, plus eight authored boss-encounter formations with progressive blocker density.
- Colour-specific Sugar collection objectives on every fourth level, with difficulty scaling.
- Level progression, local save data, coins, stars and gems.
- Booster unlock milestones: Shuffle (20), Hammer (50), Rainbow Burst (100), Crystal Nova (250); locked boosters are visibly disabled until their level milestone, with a live unlock roadmap during gameplay.
- Dedicated Settings screen for music and sound-effect preferences; Daily Spark displays the exact streak reward before claim.
- Resume validation rejects malformed boards, invalid special-piece coordinates, exhausted moves and inconsistent objective counters while preserving valid wallet/progression data.
- Persistent booster inventory and local daily login streak rewards.
- Villain boss challenges featuring Choco Doom, Jelly Jinx and Lord Licorice.
- Sparky character artwork on the home screen, gameplay HUD and wardrobe preview; equipped outfit tint/accessory badge, dialogue, help screen, adaptive in-game coaching after 10 failed attempts on the same level, match pop animation, CC0 swap/match sound effects and looping CC0 background music with saved audio toggles and subtle breathing/sway idle animation.
- Local Sparky wardrobe with 12 outfit choices and 20 accessories; owned items and equipped selections persist on-device.
- Expanding level cap: 1,000 initially, 2,000 after level 800, 5,000 after level 1,500.
- CI gameplay checks cover 288 deterministic board-generation cases across 12 progression milestones, including 9×9 shape, valid Sugar/special coordinates, clean starting boards, legal moves and blocker limits; they also cover swipe direction and boundary handling, milestone blockers, exact booster unlock boundaries and level-cap expansion.
- Early-game audit checks all 200 launch-window levels across 1,200 deterministic boards, validating objective types/targets, boss move/target tuning, match-free starts, legal opening moves, blocker limits, and eight regular plus eight boss obstacle layouts.
- Progression checkpoint audit adds 48 deterministic boards across Levels 201–5000, including the 800/1500 cap expansions and late-game milestones, checking valid objectives, move budgets, clean starts, legal opening swaps, and blocker limits.

## Deep gameplay and player-retention polish

See [`docs/PLAYER_RETENTION_POLISH.md`](docs/PLAYER_RETENTION_POLISH.md) for the detailed acceptance checklist covering level variety, difficulty fairness, Sparky/art upgrades, feedback animations, return-play rewards, reliability, online-service dependencies, and the owner-approved release sequence.

## Still required before production release

- Device-level gameplay, usability, performance and compatibility testing.
- Full character animation (beyond the current idle breathing effect) and complete outfit/accessory artwork and bespoke character animations; wardrobe selections currently apply a colour tint and an accessory badge, but do not yet provide fully illustrated costumes. Sugar-piece and background-art polish.
- A larger library of authored level layouts, additional obstacle mechanics, boss visuals and balance tuning.
- Secure account login and cloud save.
- Online leaderboard, country flags, referral tracking and festival/event service.
- Rewarded-ad and optional in-app purchase integration, with server-side purchase validation.
- Release signing, privacy disclosures, store listing and Play Store compliance.

Online services and monetization are intentionally not represented as working features until their backend, credentials and validation are integrated.

## Build

Open the project in Godot 4.8, or use the repository's GitHub Actions workflow to export the Android debug APK. The current CI build is a debug/testing artifact, not a Play Store release package.
