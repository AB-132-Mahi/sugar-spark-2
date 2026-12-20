# Sugar Spark 2.0 — Deep gameplay and player-retention polish

This plan is the working acceptance checklist for the next development pass. It deliberately separates improvements that can ship in the offline testing APK from services that need a production backend or store credentials.

## Player experience goals

A player should understand the goal quickly, feel rewarded for a clever move, see meaningful variation between levels, and always know what to do next. Rewards should encourage return visits without making progress pay-to-win.

## Phase A — Offline game quality (before device testing)

### Level design and difficulty
- [x] Automated audit for levels 1–200: objective type/target, boss move and target adjustments, blocker count/layout, and legal opening move across 1,200 deterministic board seeds. Manual play-feel/difficulty review remains open.
- [ ] Ensure tutorial levels teach one mechanic at a time; introduce blockers, colour goals, specials, and boss mechanics gradually.
- [ ] Add authored level patterns beyond the current rotating blocker formations; avoid relying on a single repeated pattern for long stretches.
- [x] Verify every generated board in the first 200 levels starts without automatic matches and has at least one legal move across six fixed seeds per level.
- [ ] Verify every objective is achievable with the board's available colours, blockers, and move budget.
- [ ] Add difficulty guardrails: avoid sudden spikes, repeated trivial levels, and late-game targets that grow faster than board throughput.
- [x] Add a deterministic level audit test for all 200 launch-window levels, including eight authored regular and eight authored boss formations, with progressive blocker density.
- [ ] Extend the deterministic audit to representative middle-, milestone-, and late-game levels.

### Feedback, animation, and feel
- [ ] Add clear swap, invalid-swap, match, cascade, special-creation, special-combo, blocker-break, objective-progress, victory, and failure feedback.
- [ ] Keep effects short and readable on low-end Android devices; never obscure the board or objective.
- [ ] Improve Sparky with proper frame-based or skeletal animation, blinking, expressive reactions, and level-specific dialogue.
- [ ] Replace outfit tint/accessory badges with genuinely distinct illustrated costume layers while preserving Sparky's recognizable silhouette.
- [ ] Review Sugar crystal art for consistent scale, contrast, readable special states, and colour-blind-friendly shape cues.
- [ ] Add reduced-motion and audio controls if the effects become more elaborate.

### Return-play loop and fairness
- [ ] Make daily rewards, streak recovery, level rewards, and booster unlocks easy to understand.
- [ ] Give players a useful free path to earn boosters; avoid pay-to-win progression.
- [ ] Add a rotating offline daily challenge only if it can be completed without a server.
- [ ] Make retry hints contextual and helpful without giving away every solution.
- [ ] Ensure reward claims are idempotent and local clock changes cannot duplicate a daily reward.

### Reliability and accessibility
- [ ] Test save/resume after pause, backgrounding, force-close, low-memory termination, and malformed save data.
- [ ] Test touch targets, safe areas, scrolling, text clipping, and portrait layout on small and large screens.
- [ ] Test long sessions for frame pacing, memory growth, heat, battery use, and audio lifecycle.
- [ ] Add colour/shape redundancy, readable text sizes, and clear disabled/locked states.
- [ ] Keep automated checks deterministic and make failures identify the exact level/seed.

## Phase B — Online services (requires backend and credentials)
- [ ] Google sign-in with secure token handling.
- [ ] Cloud save with conflict resolution and account recovery.
- [ ] Global leaderboard with display name and chosen country flag.
- [ ] Event configuration and festival calendars.
- [ ] Referral attribution and reward-abuse protection.
- [ ] Server-authoritative rewarded-ad and in-app-purchase validation.

These are not considered implemented until a real backend is connected and end-to-end tested. A local placeholder is not an online feature.

## Phase C — Store release (after owner-approved device testing)
- [ ] Run the 2–3 hour friends-and-family test and fix blocking issues.
- [ ] Create and back up the Android release signing key securely.
- [ ] Export and verify a signed Android App Bundle (AAB), not just a debug APK.
- [ ] Complete privacy policy, data-safety form, content rating, store listing, screenshots, and feature graphics.
- [ ] Complete Google Play internal/closed testing and resolve policy or crash issues.
- [ ] Publish only after the owner gives explicit approval.

## Current verified boundary

The repository currently documents a working Godot 4.8 offline match-3 core, portrait 9:16 configuration, 9×9 board, local progress/rewards, special Sugar, blocker/boss layouts, and CI-generated **debug APK**. The release checklist still requires real-device QA. The wardrobe currently uses tint and accessory badges rather than full illustrated costumes. Online services, monetization, signed AAB export, and Play Store release are not complete.

## Next execution order

1. Audit and tune levels 1–50, including objective/move balance and opening-board fairness.
2. Expand authored level/obstacle variety with deterministic tests.
3. Upgrade Sparky and Sugar visual/animation assets.
4. Harden save/resume and low-end-device performance checks.
5. Produce a fresh debug APK for owner-led mobile testing.
