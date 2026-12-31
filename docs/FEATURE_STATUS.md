# Sugar Spark 2.0 — Feature and QA Status

Updated after GitHub Actions Build #401. This is a source-code review snapshot, not a claim that the game has passed real-device QA.

## Present in the project code (automated smoke-tested areas)
- Android portrait project/export configuration and package ID `com.sugarspark.game`.
- 9×9 interactive Sugar board, tap/swipe input, matching/cascades, board recovery and generated level layouts.
- Sugar piece art, special-piece data/effects, blocker patterns and boss milestone logic.
- Level map pagination, chapter/villain labels, level frontier and expandable progression cap.
- Objective/move/score UI, combo feedback, star/coin/gem reward calculations and bounded wallet.
- Local save/load for progress, currency, booster inventory, wardrobe, audio settings and a resumable board session.
- Sparky portrait art, idle/reaction presentation and retry hint helpers.
- Background soundtrack, swap/match sound effects, music/SFX toggles and date-selected festival music profiles.
- Daily reward/streak logic and local outfit/accessory collection UI.

## Still requires real-phone verification
- Install/launch stability and portrait layout on actual Android devices.
- Touch accuracy, board clarity, screen fit, readability and safe-area spacing.
- Smooth frame rate, memory/battery/heat behavior and extended play without freeze/crash.
- Actual audio audibility, event music switching and toggle behavior on device.
- Save/resume and daily reward behavior using real device restarts and calendar transitions.
- Visual quality: gem gloss/motion, Sparky scale, animation timing, effects and overall presentation.
- Gameplay balance, objective fairness, boss difficulty and level-to-level variety from player testing.

## Not a production-ready online service yet
- Google/Gmail sign-in and cloud sync.
- Global leaderboard, server-backed country flags/rank.
- Live events and online invite/referral tracking.
- Rewarded ads, in-app purchases, purchase validation and restoration.
- Play Store signed AAB, release key, store listing assets, privacy/data-safety review and production release.

These online features and Play Store requirements must not be represented as fully delivered until implementation, credentials/backend integration and verification are complete.

## Next QA sequence
1. Install latest successful debug APK on the user's Android phone.
2. Capture first-launch, home/map, board, win/loss, pause/resume and reward screens.
3. Record reproducible defects with device/Android version and screenshots.
4. Fix critical install/crash/input/progress issues before visual tuning.
5. Repeat CI and device test after each fix; prepare release build only after the release gates are met.
