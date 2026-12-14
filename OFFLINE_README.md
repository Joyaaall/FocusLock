# Offline behavior and manual testing

## Storage and privacy

The application opens directly to tasks, without an account. Tasks are written to a versioned `tasks.json` in Android app-private documents storage. Accepted camera images are copied into that directory's `proofs/` subdirectory before completion is recorded.

- No Firebase, Google sign-in, or Cloudinary service is used.
- Images in History are local files, not network images.
- Runtime fonts come from the platform rather than a font-download service.
- Android automatic app backup is disabled in the manifest.
- Clearing app storage or uninstalling deletes the data; there is no export or sync.
- Android app-private storage is used; there is no separate app-level encryption scheme.

## Manual acceptance test

1. Open **FocusLock Offline** and confirm there is no sign-in page.
2. Create a clearly named **Photo** task. Keep Accessibility/blocking disabled.
3. Close and reopen the app. Verify the task remains.
4. If you choose airplane mode for testing, note the phone's prior connectivity and restore it afterward.
5. Open the task, select **I finished the task**, and confirm.
6. Check that completion without a photo is refused.
7. Point the camera at a non-private test scene, take a photo, and accept it.
8. Select **Confirm Completion**. Verify the task leaves the pending list.
9. Open **History**, tap the task, and verify the saved image opens.
10. Restart the app again and verify completed history and the image remain available offline.

Automated camera/widget tests use a fixture. Record the actual device result separately; an APK build or unit-test pass does not establish real-camera success. End-to-end History persistence after real capture remains a manual acceptance check for the tester.

## Failure handling

- Writes are serialized and state is published only after a successful task save.
- Corrupt or unsupported committed task files are preserved and surfaced as errors, not silently reset.
- Invalid uncommitted first-write staging is quarantined with its original bytes, including malformed UTF-8, so it does not permanently block a fresh save.
- Completed proof paths must refer to nonempty owned files, not camera-cache files or staged copies.
- The store models interrupted write/recovery states; it is not a physical power-loss guarantee and does not provide cross-process locking.
- Android camera process-death recovery is deliberately disabled until results can be associated with the correct task. Reopen the task and take a fresh photo.

## Existing blocker limitations

This phase retained the upstream Kotlin blocker. Its focus/proof pages still prevent ordinary back navigation, and new emergency exit, expiry, and session-restoration safeguards are not implemented. Leave Accessibility access disabled for general use until that safety phase is completed and verified. There is no AI approval or game reward system yet.

## Build notes

See the root README for portable commands. Gradle uses a 2 GB heap and one worker. Kotlin incremental compilation is disabled to avoid the observed Windows error when Pub-cache sources and the project occupy different drives. The toolchain itself does not need to live inside this repository.

The generated `build/` output, local SDK paths, signing material, and local environment configuration must not be uploaded to GitHub. An APK and historical development logs are kept in the sibling support folder on the current laptop, outside this source repository.
