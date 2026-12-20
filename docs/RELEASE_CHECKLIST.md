# Sugar Spark 2.0 — Release checklist

This checklist separates automated repository checks from work that requires a real Android device, release credentials, or production services. Automated checks below reflect the latest verified run; they must be rechecked after code changes.

## Automated on every CI build

- [x] Godot 4.8 imports and validates the project without script errors.
- [x] Headless game startup completes.
- [x] Gameplay logic smoke tests pass, including board generation, matching, specials, boosters, save/resume, rewards and UI helpers.
- [x] Project and Android export settings remain portrait (720×1280 project viewport; Android orientation portrait).
- [x] Android package ID remains `com.sugarspark.game`.
- [x] Android debug APK exports and uploads as `SugarSpark-Android-debug`.

Latest verified run: [Build #338](https://github.com/AB-132-Mahi/sugar-spark-2/actions/runs/50623168161) — commit `f31ba6b38656333933a030c938c3a31ccff0c30b`. The uploaded debug APK artifact is 28,756,024 bytes (about 27.4 MiB) and is retained by GitHub Actions until 3 January 2027.

## Required before friends-and-family device testing

- [ ] Install the latest debug APK on multiple Android screen sizes and OS versions.
- [ ] Verify portrait orientation, touch/swipe accuracy, 9×9 board legibility, safe-area spacing and every screen's scrolling.
- [ ] Play early, milestone and boss levels; verify no dead boards, stuck animations, invalid moves or impossible objectives.
- [ ] Test pause, resume, app background/foreground, force-close recovery and corrupted-save recovery.
- [ ] Verify audio toggles, daily reward day boundaries, wallet caps, booster inventory and wardrobe persistence.
- [ ] Check frame rate, memory use, battery/heat and crash logs during a 2–3 hour session.

## Required before Google Play production release

- [ ] Create and securely back up the release signing key; configure signed Android App Bundle (AAB) export.
- [ ] Confirm final application ID, version name/code, target SDK and supported device configuration.
- [ ] Complete privacy policy, data-safety disclosures, content rating, store listing, screenshots and feature graphics.
- [ ] Integrate and test account login/cloud save, leaderboard, country flags, events and referrals only when their production backend is ready.
- [ ] Integrate rewarded ads and optional in-app purchases with consent, server-side purchase validation and restore flows.
- [ ] Complete Google Play internal/closed testing and resolve all blocking crashes and policy issues.

## Current release boundary

GitHub Actions currently produces a **debug APK for testing**, not a signed Play Store release. Online services and monetization are not considered working features until their backend, credentials and validation are integrated. Device testing and release signing remain explicit gates; a green CI build does not replace them.
