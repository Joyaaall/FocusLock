# GitHub handoff

## Before publishing

1. Resolve upstream reuse/distribution permission; read `ATTRIBUTION.md`.
2. Review staged/tracked files for private data. Keep local SDK paths, credentials, signing keys, photos, APKs, caches, and the sibling support folder out of source control.
3. Run the documented tests and an Android build from this directory.
4. Finish the manual phone acceptance test in `OFFLINE_README.md`.

This preparation does not publish anything, create a GitHub repository, or claim remote CI has passed.

## Remotes

`upstream` is the original author's repository. No personal `origin` is configured. Do not push local work to the upstream author's repository.

After permission is resolved, create your own empty repository on GitHub and configure its exact URL:

```sh
git remote -v
git remote add origin https://github.com/YOUR-USERNAME/YOUR-REPOSITORY.git
git push -u origin local-offline
```

The first push above publishes the `local-offline` branch, not a new app release. To publish under another branch name, choose that explicitly before pushing. Review all outgoing commits; the retained history and upstream assets remain subject to the unresolved attribution/licensing note.

## Included workflow

`.github/workflows/flutter-checks.yml` runs dependency resolution, analysis, and automated tests on pushes, pull requests, or manual dispatch after upload. It pins checkout to a verified official action commit and Flutter to the version/hash used for local verification. It requires only read access to repository contents.

The workflow does not publish an APK, deploy a backend, use account secrets, or bypass the publication permission check above. Remote execution remains unverified until it is actually run in your own repository.
