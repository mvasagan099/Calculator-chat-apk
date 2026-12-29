# Calculator Messenger

> **Simplified 1-on-1 + Private Vault Version:** This branch (`codex/optimized-auth-media-release`) is streamlined to core **1-on-1 messaging** and the encrypted **Private Vault**, keeping the **calculator disguise, secret PIN unlock/change flow, and auto-relock** intact.
>
> The preserved full version (with voice calls, video calls, group chats, status updates, encrypted backup/restore, polls, stickers/GIFs, scheduled/starred messages, edit history, location sharing, voice notes, wallpapers/folders, storage manager/diagnostics, app updater, and 13 launcher icons) is available on the [`full-version` branch](https://github.com/mvasagan099/Calculator-chat-apk/tree/full-version) and the [`v1.0-full` tag/release](https://github.com/mvasagan099/Calculator-chat-apk/releases/tag/v1.0-full). Calculator + secret PIN unlock remain in both versions.
>
> **Switching versions:** Run `flutter pub get` (reinstall dependencies) and review environment/schema notes (`LIVEKIT_*` vars and call/group/extra tables remain on the backend for `full-version` compatibility).

A Flutter Android app that opens as a functional calculator and unlocks a private messaging UI after the owner enters their configured PIN and presses `=`.

**Phase 1 runs locally without service credentials.** Its messenger screens contain clearly labelled, read-only development fixtures. They never impersonate Supabase messages or send messages/calls. Existing connected-mode source and backend files are preserved for Phase 2 deployment and testing.

Android 10/API 29 and above. Flutter 3.44.0, Dart 3.12.0, Riverpod, GoRouter and Supabase Flutter. Light/dark themes and responsive portrait/landscape layouts are included.

## Real data and encrypted SQLite

Connected messaging now uses **Supabase PostgreSQL/Realtime for shared data and encrypted SQLite for offline history/outbox**. Existing encrypted cache files migrate without resetting PINs or changing pending message IDs. Saves update only changed collections, skip unchanged writes, and run encryption/decryption in a worker. **111 Flutter tests and 37 tooling tests pass**, with clean analysis. In the desktop 4,000-message benchmark, median single-chat save time was about **225 ms → 23 ms**; these are not phone measurements.

Your public Supabase configuration is prepared in ignored connected-mode files for project `vjjvfshpzihbrdakbzct`; the preview configuration is preserved. Live validation/deployment is still blocked by cloud proxy/API access and missing authorized schema/test-account access. See [data architecture, measurements and activation steps](docs/DATA_STORAGE.md). No live two-device messaging or new connected APK is claimed.

## PIN responsiveness update

PIN verification retains the existing 600,000-iteration salted PBKDF2 verifier and Keystore protection. Android uses a standard JCA worker; other hosts retain isolated Dart derivation without unnecessary timer waits. Clean successful checks skip redundant secure-storage writes; wrong attempts/backoff/reset persistence remain enforced. The calculator displays normal results immediately, keeps keys responsive and cancels stale unlock results. **95 Flutter tests and 37 tooling tests pass**; analysis is clean. Optional ARM64 profile comparisons and duration-only developer instrumentation are documented in [PIN performance](docs/PIN_PERFORMANCE.md). Desktop measurements are not Android benchmarks; no new profile APK/device performance is claimed.

## Phase 7 live activation status (historical checkpoint)

The owner reports a successful GitHub Actions **preview APK**, passing static package/signature/SDK/known-secret checks and installation/basic operation on Android. This supersedes older blanket “no APK exists” statements. Its run URL/hash were not independently accessible here. A preview is not a verified live messenger.

**Connected APK and live backend: BLOCKED pending staging configuration.** At that checkpoint no project/public configuration, remote schema/history access or disposable accounts were available. The owner has since supplied the project and public configuration; remote inspection/test-account access remains outstanding. See the current SQLite/data section above. GitHub Actions API access returns Forbidden; existing repository variables/secrets cannot be inspected here. Historical checks passed: analysis, 87 Flutter tests (one hosted skip), eight PostgreSQL suites/two concurrency checks, seven Edge tests, 36 tooling tests and workflow lint. The hosted runner reported 16 BLOCKED scenarios. No remote migrations/functions/workers were applied. Application E2EE remains disabled.

See [Phase 7 evidence, deployment consent and exact owner actions](docs/PHASE7_ACTIVATION.md). The existing Android SDK fix, runner disk cleanup and corrected APK verification are preserved. Expected connected artifact after a successful workflow: **calculator-messenger-debug-connected**; no connected checksum or two-device/provider success is claimed.

## Phase 6 release status (historical)

**DEVELOPMENT — not production/beta certified.** A demonstrated cache race across relocking/account changes is fixed. **87 Flutter tests**, eight PostgreSQL suites/two concurrent transaction checks, seven Edge tests, 29 release/config/JDK-signature tooling tests and 17 native Signal checks pass; analysis is clean. See the [release audit and gates](docs/PHASE6_RELEASE.md) and [two-phone test procedure](docs/DEVICE_ACCEPTANCE.md).

At the Phase 6 checkpoint no APK/AAB had been produced in this environment because the official artifact host returned proxy CONNECT 403; the later owner-reported preview success is recorded above. Supabase/LiveKit/FCM deployment, two-account/device media, Android privacy/stability and signing remain BLOCKED. Application E2EE is not enabled. The existing debug CI workflow is preserved; a new manually gated workflow prepares owner-signed **development** APK/AAB artifacts when protected configuration exists. It does not publish an app or certify release gates. [Signing/download instructions](docs/RELEASE.md).

## Phase 5 status (historical)

Advanced calling source adds group voice/video rooms, participant invitations/rejoin/leave/removal, call waiting, retry-safe initiation, scoped room tokens, network indicators/audio fallback, MediaProjection controls and privacy-preserving incoming-call actions. **83 Flutter tests, eight PostgreSQL suites plus two concurrent transaction checks, seven Edge tests and 11 public-config tests pass locally.** See the [Phase 5 calling report and acceptance matrix](docs/PHASE5_CALLS.md).

**Actual calls, notifications and screen capture were not device-verified at this historical checkpoint. Its APK attempt failed:** the official Flutter artifact host still returns HTTP 403. Supabase/LiveKit/Firebase credentials, staging accounts, physical devices and release signing remain unavailable. Multi-device calling, PiP and Telecom are disabled/unimplemented; application E2EE remains disabled. Connected mode now requires 11 migrations and nine coordinated Edge Functions.

## Phase 4 status (historical)

**Application E2EE remains disabled.** The isolated official Signal Java/JNI prototype passes 17 genuine protocol/integrity checks; no Flutter crypto bridge, encrypted message transport or cryptographic multi-device identity is being represented as complete. Existing direct/group messages and media remain server-readable. See the [encryption assessment and design](docs/ENCRYPTION_DESIGN.md).

Connected-mode source now includes disappearing messages, view-once photos/videos, opt-in device/session approval and revocation, separate online/photo/invitation privacy, and stronger cache/media cleanup. **66 Flutter tests, seven PostgreSQL suites, five Edge tests and the native probe pass locally.** Hosted/new provider flows and Android behavior remain blocked. The [Phase 4 feature-status report](docs/PHASE4_SECURITY.md) separates implementation from verified scope and gives the coordinated rollout steps.

## Phase 3 status (historical)

Connected-mode improvements include encrypted local chat wallpapers, stable message ordering, paginated-history refresh, safer offline retries/read acknowledgments, presence privacy and lifecycle cleanup, bounded attachment forwarding/downloads, audio/recorder cleanup and call-end retry. **53 Flutter tests, five Edge tests, four PostgreSQL suites and 11 public-config tests pass.** One hosted Flutter test is skipped; the hosted runner reports 16 BLOCKED scenarios.

The Android debug build still fails on the official Flutter Maven host's proxy CONNECT 403. No APK/checksum or hosted Supabase/LiveKit/FCM success is verified. No physical devices or release keystore are available. See the [Phase 3 report and acceptance matrix](docs/PHASE3_BETA_READINESS.md) for changes, evidence and precise owner steps. This is not a beta-ready release.

## Run Phase 1

Install Flutter, a full JDK 21 and Android SDK 36. This cloud checkout has the tools under `/workspace/toolchains`; `scripts/flutterw` selects them. On other machines it uses Flutter from PATH.

```sh
./scripts/flutterw pub get --enforce-lockfile
./scripts/flutterw analyze
./scripts/flutterw test
./scripts/flutterw run
```

1. On a fresh installation, create and confirm a **4–8 digit PIN**.
2. Setup returns to the calculator without unlocking the messenger.
3. Enter your PIN and press `=` to open the local preview.
4. Use Chats, Updates, Calls, Groups, Settings, profile and conversation screens. Search and navigation work; sample message composition and calling are explicitly disabled.
5. Return to Calculator, background the app or let the idle timeout expire to relock. Every cold launch starts at the calculator after setup.

The PIN is never hardcoded or stored as plaintext. A salted PBKDF2-HMAC-SHA256 verifier (600,000 iterations) and persistent exponential attempt backoff live in Android Keystore-backed secure storage. Optional biometric unlock is enabled from Settings after PIN confirmation and requires an enrolled device biometric. FLAG_SECURE protects recent-app previews. Actual Keystore, biometric, OEM and screenshot behavior still require device testing.

Local preview PIN/settings use a separate namespace from connected-account PIN/settings. Changing a PIN requires its current value. There is no local recovery bypass; clearing app data resets the development preview. Existing longer PIN verifiers from earlier builds remain accepted, but new PINs use the requested 4–8 digit range.

## Build Android APKs

```sh
./scripts/flutterw build apk --debug
./scripts/flutterw build apk --release
```

Expected paths after a successful build:

- `build/app/outputs/flutter-apk/app-debug.apk`
- `build/app/outputs/flutter-apk/app-release.apk`

**The preview APK is owner-reported built and installed through GitHub Actions; no APK bytes are present in this cloud checkout.** The older local Phase 6 debug attempt failed on official Flutter artifact HTTP 403. Connected compilation/installation and owner-signed release remain unverified. See the [latest debug log](docs/phase6-debug-build.txt), [Phase 6 report](docs/PHASE6_RELEASE.md) and [release instructions](docs/RELEASE.md).

Debug signing uses Android's standard development key. A distributable release requires your private signing configuration in ignored `android/key.properties`. Without valid signing inputs and an existing keystore, release tasks now fail closed; no production credentials or debug-signing fallback are invented.

## GitHub Actions build fallback

`.github/workflows/android-debug.yml` installs the exact official Flutter version, runs locked dependency resolution, analysis and tests, builds a signed debug APK and verifies its signature, application ID, minimum API and known secret formats. On success it uploads **calculator-messenger-debug-preview** or **calculator-messenger-debug-connected**, including SHA-256 and metadata. Build logs are uploaded on failure. Workflow lint passed and the source was pushed to [codex/phase2-apk-verification](https://github.com/mvasagan099/Calculator-chat-apk/tree/codex/phase2-apk-verification). GitHub API access is blocked in this environment; the owner-reported successful preview run is distinguished from the still-unverified connected artifact. See [download/run instructions](docs/RELEASE.md).

For connected builds, first prepare public config and Android Firebase resources:

```sh
python3 scripts/prepare-client-config.py --mode connected \
  --input config/local.json --output config/build-public.json \
  --firebase-android android/app/google-services.json
./scripts/flutterw build apk --debug --dart-define-from-file=config/build-public.json
```

Omit `--firebase-android` only when Firebase identifiers are absent; Supabase messaging can be tested before notifications. The validator rejects server credentials/test passwords and checks the console Android package and matching Firebase IDs. Generated resources/config are ignored by Git.

## Phase 2: connect real services

Phase 1 is selected by the `LOCAL_UI_PREVIEW` Dart define, which defaults to `true`. To select the preserved connected implementation, set it to `false` and supply the **public** `SUPABASE_URL` and `SUPABASE_ANON_KEY` values. The template `config/example.json` selects connected mode; replace its example identifiers in an ignored `config/local.json` file before using it.

```sh
./scripts/flutterw run --dart-define-from-file=config/local.json
```

Follow the [Phase 2 handoff](docs/PHASE2.md), [current verification report](docs/PHASE7_ACTIVATION.md), [hosted-test guide](docs/HOSTED_TESTS.md) and [provider setup guide](docs/DEPLOYMENT.md). Connected mode requires account authentication and a separate account-bound PIN. A local preview PIN never authorizes a Supabase session.

Never put Supabase service-role keys, LiveKit secrets, Firebase service-account JSON, signing passwords or private keystores in Flutter config or Git. Client configuration is compiled into APKs and is public.

## Architecture and verification

`lib/features/calculator` contains arithmetic and calculator UI. `lib/core/security` contains PIN/session protection; `lib/features/preview` contains isolated local fixtures and Phase 1 navigation. Connected features, typed models, repositories and services remain separated under `lib/features`, `lib/models`, `lib/repositories` and `lib/core`.

The retained Supabase migrations/Edge Functions, private Storage policies, authenticated Realtime paths, media, LiveKit and FCM integration code are **not validated hosted services**. No provider target or attached Android devices were supplied to this cloud session; the owner separately reports preview installation. Optional phone OTP, address-book sync and application E2EE are not implemented. Group calling has source/local tests but no verified device media. HTTPS/RLS are not E2EE.

See [test evidence](docs/TESTING.md) and [security model](docs/SECURITY.md). The hosted two-account test is explicitly skipped until disposable verified accounts and public configuration are supplied. Backend checks can be reproduced with:

```sh
./scripts/test-database.sh
deno check --config supabase/functions/deno.json supabase/functions/*/index.ts supabase/tests/hosted*.ts
deno test --allow-env=BUF_BIGINT_DISABLE --config supabase/functions/deno.json supabase/functions/_shared/*_test.ts
```

Use the existing checkout in future cloud tasks; no additional worktree is needed. The source and debug workflow were pushed to `codex/phase2-apk-verification`; workflow execution and artifacts must be verified separately.

Firebase SDK wiring uses Google Services plugin **4.5.0** with ignored `android/app/google-services.json`. CI accepts the console file as raw JSON in the `FIREBASE_ANDROID_CONFIG` secret (existing variable fallback retained). See [Firebase setup](docs/DEPLOYMENT.md#firebase-cloud-messaging) for required owner configuration and [current verification](docs/TESTING.md#firebase-sdk-configuration-check). Notification delivery is unverified without the owner configuration and an Android device.
