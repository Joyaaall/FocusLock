# GitHub maintenance

## Repository and branch mapping

- Owner's repository (`origin`): https://github.com/Joyaaall/FocusLock
- Original author's repository (`upstream`): https://github.com/Kyeom-1/FocusLock
- Local development branch: `main`.
- Publication branch on the owner's repository: `main`.

Keep upstream attribution and the unresolved permission notice in `ATTRIBUTION.md`. Publishing the code does not establish a license grant for the original source or assets.

## Before future pushes

1. Check `git status` and review the outgoing diff/commits.
2. Exclude credentials, local SDK paths, signing keys, camera proof data, APKs, caches, and the sibling support folder.
3. Run `flutter test` and `flutter analyze --no-fatal-infos` after app changes, and build/test an Android APK when native behavior changes.
4. Run the manual phone acceptance checks in `OFFLINE_README.md`; screenshots are not a substitute for persistence checks.

From the local `main` branch, push explicitly to the owner's `main` branch without overwriting unrelated remote history:

```sh
git remote -v
git push origin HEAD:main
```

Do not push this derived work to the original author's `upstream` repository. Never embed access tokens in Git remote URLs or commit them to files. Revoke credentials exposed in chat and use a secure credential manager or browser/device login for future operations.

The owner's earlier browser-upload commits are preserved in history. Their uploaded root APK and image copies were retained; new generated plugin metadata is excluded from tracking. Prefer GitHub Releases for future APK distribution rather than adding more binaries to source commits.

## Screenshots and workflow

The README uses six processed images in `docs/screenshots/`. Personal calendar/home-screen content and original image metadata are excluded; the restriction toast is cropped separately. This directory is not a Flutter runtime asset bundle.

`.github/workflows/flutter-checks.yml` runs dependency resolution, analysis, and automated tests for pushes, pull requests, and manual dispatch. Checkout and Flutter are pinned. It requires only read access to repository contents and does not publish APKs, deploy a backend, or use account secrets. Check the actual Actions run for its current result; local verification does not certify remote CI.
