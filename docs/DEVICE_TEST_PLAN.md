# Sugar Spark 2.0 — Android Device Test Plan

This checklist is for the first real-phone pass of the GitHub Actions debug APK. A green CI export is not a substitute for device testing.

## Before installing
- [ ] Download the newest `SugarSpark-Android-debug` artifact from the latest successful Android APK Build run.
- [ ] Extract the APK from the ZIP and confirm the file is named `SugarSpark-debug.apk`.
- [ ] If replacing a previous test build, uninstall the old build only if Android reports a signature/package conflict; otherwise install over it.
- [ ] Confirm Android allows installation from the download source.

## First launch and portrait UI
- [ ] App launches directly into Sugar Spark branding (no Godot splash/branding).
- [ ] Portrait orientation stays locked; rotating the phone does not turn the game sideways.
- [ ] Home, map, gameplay, help, reward and pause screens fit the phone without clipping.
- [ ] Headings and action labels are readable at normal phone distance; no tiny text or overlapping HUD.
- [ ] 9×9 board shows all 81 cells clearly, including the bottom row and Sparky/HUD area.
- [ ] Buttons have enough touch area and do not block board interaction.

## Gameplay and responsiveness
- [ ] Tap-select + adjacent tap swap work consistently.
- [ ] Swipe in all four directions performs one swap only; short taps/diagonal drags do not trigger unintended moves.
- [ ] Invalid swaps return cleanly; legal swaps clear and refill the board.
- [ ] Matches, cascades, special Sugar effects and blocker breaks remain visually understandable.
- [ ] No dead board remains stuck; shuffle/recovery works.
- [ ] 10–15 minutes of continuous play has no freeze, crash, severe frame drop or input delay.
- [ ] Android Back opens the in-game pause/home flow; backgrounding and resuming preserves the level.

## Art, animation and sound
- [ ] Sugar crystals are glossy/contrasting and distinct by shape/color, including color-blind clarity where practical.
- [ ] Idle gem movement is subtle, not distracting or stuttery.
- [ ] Sparky is visible at a useful size and does not cover board cells or objective text.
- [ ] Match, combo, booster and boss feedback are visible and not too slow.
- [ ] Background music is gentle; swap/match/booster/bomb sounds are distinct.
- [ ] Music/SFX toggles persist after restart and actually mute the intended audio.

## Progression, rewards and persistence
- [ ] Map shows current, completed, locked and boss levels clearly.
- [ ] Level 5 boss and milestone obstacle layouts can be played and defeated.
- [ ] Win/loss, rewards, next level and retry flow are correct.
- [ ] Daily reward can be claimed once per day; streak/reward preview is understandable.
- [ ] Close/reopen app and verify unlocked level, wallet, wardrobe and settings persist.
- [ ] Pause or background mid-level, resume, and verify board/moves/objective remain intact.

## Record issues
For each issue record: phone model + Android version, screen, steps to reproduce, expected result, actual result, and screenshot/video if possible. Prioritize:
1. Crash, freeze, install/launch failure, lost progress.
2. Board clipping, unusable controls, wrong moves or broken objectives.
3. Audio bugs and major performance drops.
4. Visual polish, balance and smaller presentation issues.

## Release gate
- [ ] At least one real Android phone completes multiple levels without a blocker.
- [ ] No known crash/freeze or progress-loss issue remains.
- [ ] All major screens fit the target portrait phone.
- [ ] Debug APK is still only for testing; Play Store release needs a signed release bundle, store assets, privacy/compliance review and final QA.
