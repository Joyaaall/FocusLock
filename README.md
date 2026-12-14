# FocusLock

### Finish your task before returning to distracting apps.

FocusLock is an offline Android app that connects everyday tasks with focused work sessions. Users create a task, choose a duration, and restrict selected distracting apps while they work. For tasks that use photo completion, they capture a photo before marking the task finished.

The goal is simple: help someone follow through on “I’ll clean my room” instead of losing the next half hour to their phone.

## The problem

A checklist records what we intend to do. A timer records how much time has passed. Neither necessarily changes what happens when we open a distracting app.

FocusLock brings task planning, app restrictions, and a completion record into one flow. It is designed for ordinary tasks such as cleaning a desk, organizing books, or finishing a study session.

## How it works

1. **Create a task.** Add a title, description, priority, and focus duration.
2. **Choose distractions.** Select apps from the supported blocking list.
3. **Start the session.** The countdown begins, and the accessibility-based blocker restricts selected apps when permission is enabled.
4. **Do the task.** Opening a restricted app returns the user to the home screen with a reminder.
5. **Record completion.** For a Photo task, take and accept a photo, then confirm completion.
6. **Review progress.** Completed tasks and saved photos appear in History.

### Example

Create a task called **“Clean my desk”**, choose a 25-minute session, and select YouTube and Instagram as distractions. After cleaning, take a completion photo and confirm. FocusLock saves the result locally and ends the session’s restrictions.

## Current features

- Task creation with priority and duration settings.
- A visible focus countdown.
- Optional app restrictions through Android Accessibility access.
- Photo-based, self-confirmed completion.
- Local task and photo storage that persists across app restarts.
- Completed-task history and daily progress.
- A core workflow that does not require an account, backend, or internet connection.

The current blocking list contains **TikTok, Facebook, Instagram, YouTube, and Reddit**.

## Why a completion photo?

A photo gives the user a record of what they finished and adds a deliberate step before leaving the session.

**The current app does not use AI to evaluate photos.** Completion is self-confirmed; a submitted image is not independent proof that the task was completed.

## Privacy and offline use

Tasks and proof photos stay in the app’s private storage on the device. FocusLock does not upload them to Firebase, Cloudinary, or an AI service.

Users do not need to create an account or provide an API key. Clearing app storage or uninstalling the app removes the saved data.

## Screenshots

<table>
  <tr>
    <th>Task dashboard</th>
    <th>Create a task</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/task-list.png" width="260" alt="FocusLock task dashboard"></td>
    <td><img src="docs/screenshots/create-task.png" width="260" alt="Task creation screen"></td>
  </tr>
  <tr>
    <th>Focus session</th>
    <th>App selection</th>
  </tr>
  <tr>
    <td><img src="docs/screenshots/focus-session.png" width="260" alt="Active focus session"></td>
    <td><img src="docs/screenshots/settings.png" width="260" alt="Supported distraction apps"></td>
  </tr>
</table>

### Restriction reminder

<img src="docs/screenshots/blocking-notice.png" width="575" alt="Reminder shown when a restricted app is opened">

## Built with

| Component | Technology |
|---|---|
| Interface and application logic | Flutter and Dart |
| Android blocking and notifications | Kotlin |
| State management | Provider |
| Task persistence | Local JSON storage |
| Proof photos | App-private files |
| App-selection preferences | SharedPreferences |

The project includes **40 automated tests** covering storage, completion, photo handling, startup, and history, including failure and recovery cases.

## Try the prototype

With Flutter and the Android build tools installed, connect a physical Android phone with USB debugging enabled:

```sh
flutter pub get
flutter run
```

To run the automated tests:

```sh
flutter test
```

## Prototype scope

This version demonstrates the task → focus → photo → completion flow.

AI before-and-after photo comparison, game rewards, and an installed-app picker are not implemented. In-app emergency exit and automatic-release safeguards also remain future work, so app blocking should be demonstrated in a controlled setting rather than treated as production-ready lockdown software.


