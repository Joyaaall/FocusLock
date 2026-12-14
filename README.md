# FocusLock Offline

An Android, local-first task-and-photo prototype that forms the foundation of a chore-game app. Built with Flutter and native Kotlin, based on [Kyeom-1/FocusLock](https://github.com/Kyeom-1/FocusLock).

> **Prototype safety:** Leave Accessibility/app blocking disabled while testing this storage milestone. The inherited blocker does not yet have the planned emergency-exit and expiry safeguards.

## What works

- Create tasks without signing in or configuring a backend.
- Save tasks across app restarts in private on-device storage.
- Capture a completion photo and retain a persistent private copy.
- Complete tasks manually and view saved proof photos in History.
- Use the core task/photo flow without internet access.
- Report save failures without publishing an unsaved completion.

Photos are **self-confirmed evidence, not AI-verified proof**. The application no longer uses Firebase, Google sign-in, Cloudinary uploads, or runtime font downloads. The tested release APK does not request Android's Internet permission.

## Requirements

- Flutter **3.50.3** (Dart bundled with Flutter).
- Android SDK, platform/build tools for API **36**, and NDK **28.2.13676358**.
- JDK **21** for the Android build.
- A physical Android phone with USB debugging enabled. No emulator is required.

The Android project uses AGP 9.3.1, Kotlin 2.4.20, and Gradle 9.5.0. Use `flutter doctor -v` to validate your local setup. Other toolchain versions have not been verified for this checkout.

## Quick start

Run these commands from the repository root:

```sh
flutter pub get
flutter test
flutter analyze --no-fatal-infos
flutter devices
flutter run -d YOUR_DEVICE_ID
```

No Firebase project, API key, cloud account, or environment secret is required.

### Build an ARM64 APK

```sh
flutter build apk --release --target-platform android-arm64
adb -s YOUR_DEVICE_ID install -r build/app/outputs/flutter-apk/app-release.apk
```

The release build currently uses the local debug signing key for sideload testing. It is **not configured for Play Store distribution**. Select a different target for a non-ARM64 device.

### Windows development shell

If Flutter and Java are already on PATH, use your existing terminal. Alternatively:

1. Copy `scripts/dev-env.example.cmd` to `scripts/dev-env.local.cmd`.
2. Set your local SDK/JDK paths in the copied file.
3. Open `scripts/dev-shell.cmd`.

The local environment file and generated Android `local.properties` are ignored by Git. The environment file for the current laptop is already configured, but it must not be committed.

## Tests and checks

```sh
flutter test
flutter analyze --no-fatal-infos
git diff --check
```

Tests cover local persistence, serialized writes, failed/corrupt/interrupted storage, UTF-8 recovery, photo ownership and cleanup, completion, bootstrap, and offline history views. Widget camera tests use an explicitly injected fixture; they do not replace real-camera testing.

The current Flutter SDK reports framework deprecation **info** messages. `--no-fatal-infos` allows those while retaining failures on warnings and errors. A GitHub Actions workflow is included for tests and analysis; it has not been run on a remote repository yet.

For manual phone checks, storage behavior, and limitations, read [OFFLINE_README.md](OFFLINE_README.md).

## Project layout

```text
lib/
  models/        Task and app-selection models
  providers/     Local task state and existing focus/blocking state
  screens/       Task, focus, proof, history, and settings UI
  services/      Local repository, photo storage, camera, native channels
  widgets/       Reusable UI
android/         Native Android blocking and notifications
test/            Automated tests
scripts/         Portable development shell and local-config example
docs/upstream/   Original upstream README, retained for attribution
```

## Not implemented yet

- AI before/after comparison or automatic cleaning approval.
- The Desk Goblin, XP, restored game rooms, or other game rewards.
- A picker for every installed app; the inherited app list is still fixed.
- New blocker safety, session expiry, or reliable active-session restoration.
- Cloud sync, export, or additional app-level file encryption.

Uninstalling or clearing app storage removes local tasks and photos. If Android terminates the app during camera capture, reopen the task and take a fresh photo; unidentified abandoned captures are not assigned to another task.

## GitHub handoff and attribution

This is a **local repository**, not a published GitHub project. `upstream` points to the original repository; no personal `origin` has been configured. See [GITHUB_HANDOFF.md](GITHUB_HANDOFF.md) for publishing steps.

**Upstream reuse/distribution permission is unresolved because no license was found in the inspected upstream checkout.** No license has been invented or assigned to the original code. Resolve that permission before public publication or redistribution. See [ATTRIBUTION.md](ATTRIBUTION.md).
