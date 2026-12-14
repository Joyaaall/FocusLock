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

## Screenshots

Real-device screenshots supplied by the tester. Status/navigation bars were cropped, and the restriction notice is shown without the personal home screen or calendar. These images document the UI; they do not establish every persistence or safety acceptance check.

<table>
  <tr><th>Dashboard</th><th>Task list</th></tr>
  <tr>
    <td><img src="docs/screenshots/dashboard.png" alt="Offline dashboard with completed tasks" width="260"></td>
    <td><img src="docs/screenshots/task-list.png" alt="A pending clean-the-room task" width="260"></td>
  </tr>
  <tr><th>Create a task</th><th>Focus session</th></tr>
  <tr>
    <td><img src="docs/screenshots/create-task.png" alt="Task creation with priority, duration, and photo evidence options" width="260"></td>
    <td><img src="docs/screenshots/focus-session.png" alt="Active focus countdown for the cleaning task" width="260"></td>
  </tr>
</table>

### Hardcoded app selection

<img src="docs/screenshots/settings.png" alt="Settings with the five fixed distraction-app options" width="300">

The installed-app picker was cancelled. This version retains **TikTok, Facebook, Instagram, YouTube, and Reddit** as the fixed options.

### Restriction notice

<img src="docs/screenshots/blocking-notice.png" alt="That app is restricted during your focus session" width="575">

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

The current Flutter SDK reports framework deprecation **info** messages. `--no-fatal-infos` allows those while retaining failures on warnings and errors. A GitHub Actions workflow is included for tests and analysis; inspect the latest [Actions run](https://github.com/Joyaaall/FocusLock/actions) rather than assuming a local test pass establishes remote CI success.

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

Development repository: [Joyaaall/FocusLock](https://github.com/Joyaaall/FocusLock). The original author's repository remains configured separately as `upstream`; `origin` is the owner's repository. See [GITHUB_HANDOFF.md](GITHUB_HANDOFF.md) for remote and maintenance details.

**Upstream reuse/distribution permission is unresolved because no license was found in the inspected upstream checkout.** No license has been invented or assigned to the original code. Resolve that permission before public publication or redistribution. See [ATTRIBUTION.md](ATTRIBUTION.md).
