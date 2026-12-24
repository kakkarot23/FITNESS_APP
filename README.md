# J_Fitness

**An offline-first Android routine tracker built with Flutter and Kotlin.** Record what you actually did, inspect progress by day or category, and keep an Excel backup in a folder you control.

<p>
  <a href="docs/screenshots/today.png"><img src="docs/screenshots/today.png" width="248" alt="Today with tree, profile and next activity"></a>
  <a href="docs/screenshots/trend.png"><img src="docs/screenshots/trend.png" width="248" alt="Seven-day score trend with selected date"></a>
  <a href="docs/screenshots/profile.png"><img src="docs/screenshots/profile.png" width="248" alt="Profile showing the daily target and backup controls"></a>
</p>

The home screen tracks two different achievements. **Goku** shows how many of today's tasks you have finished. **The tree** remembers every day you completed all essential activities. The profile starts over at 4 AM local time. The tree keeps growing across years.

[Build and run](#build-and-run) · [Daily routine](#daily-routine) · [Journal](#journal) · [Progress](#progress) · [Mentor](#mentor) · [Profile](#profile) · [Backup and restore](#backup-and-restore) · [Developer guide](#developer-guide)

> The screenshots use the real Flutter widgets with 40 days of fictional activity data. Select an image to open it at full size. The Android file picker, Google account chooser and notification permission prompts belong to the device and vary by provider.

## Output for version 1.3.0+4

| Output | Result |
| --- | --- |
| Flutter tests | All 14 passed, including report persistence, check-ins and Excel recovery |
| Android release | The last recorded release build produced a 55.9 MB APK at `build/app/outputs/flutter-apk/app-release.apk` |
| Excel export | One `.xlsx` workbook with eight sheets, three charts and embedded recovery data |

The gallery below includes 32 screenshots. Start with [Today](docs/screenshots/today.png), open a [water check-in](docs/screenshots/water.png), then review the [daily history](docs/screenshots/history.png).

## Build and run

The repository contains the Android project, Dart source, artwork, tests and documentation. You supply your own local login password and Android signing credentials. The public source contains no personal APK or release key.

1. Install Flutter with Dart 3.14.3 or newer in the 3.x series, Android SDK tools, JDK 17 and Python 3. Run `flutter doctor -v` and resolve any Android toolchain issues. The project targets Android phones starting at API 24.
2. Clone the repository and create a private login verifier. Use `python3` or `py` if that is your Python command.

```sh
git clone https://github.com/kakkarot23/FITNESS_APP.git
cd FITNESS_APP
python tool/setup_login.py
flutter pub get
flutter devices
flutter run
```

3. Enter **Jayesh** and the password you chose. The helper prompts privately and writes a salt and PBKDF2 verifier to the ignored `signing/login.properties`. It refuses to replace an existing verifier. To change the initial build password, move the old file to a private location, rerun the helper and rebuild.
4. Open the gear to set a display name and daily minimum. To enable alerts, open **Mentor → Preferences → Daily reminders** and allow Android notifications.

<p>
  <a href="docs/screenshots/login.png"><img src="docs/screenshots/login.png" width="248" alt="Local sign-in with empty password field"></a>
  <a href="docs/screenshots/settings.png"><img src="docs/screenshots/settings.png" width="248" alt="Daily minimum slider and display name"></a>
</p>

**Account scope.** This build has one local user. Changing the display name does not rename the login or create a second data store. Use **Profile → Sign out** to return to the login screen. The password gates the UI. It does not encrypt SQLite or Excel, and a distributed binary contains a password verifier. Use a unique password and keep personal builds private.

## Reporting in version 1.3

After one successful sign-in the app remembers this device until **Profile → Sign out**. The login screen has **Forgot username or password?**. It shows the local username and lets you choose a new password after confirming the Android device screen lock. Set up a PIN, pattern or password on the phone first. A reset is local to this installation and preserves the activity database. Anyone who can confirm the device credential can reset this local password.

**Today → Due** opens the latest unanswered task. On launch, return to the app, or when a task becomes due, the app shows one check-in. The remaining tasks are available from Due. **Yes** completes simple checklist activities or opens the details required for a time, measurement, meal, reading or reflection. **No** saves Not completed. **In 15 min** postpones the prompt. **Close** leaves it unanswered. Use Settings to turn automatic pop-ups and scheduled notifications on or off separately.

Allow notifications in Android. Expand a reminder to see Yes, No and 15 min. These actions bring the app forward for reporting. When signed out, sign in before answering. Delayed reminders from a prior routine day cannot overwrite the new day.

For a manual correction, tap the activity name, choose Report, enter the actual total or details and tap Save. Wait for the saved message. If the local write fails, check the form and retry. A local save is independent of the Drive write.

## Daily routine

### Plan the day

<p>
  <a href="docs/screenshots/routine.png"><img src="docs/screenshots/routine.png" width="248" alt="Scheduled activities with clock times and completion states"></a>
  <a href="docs/screenshots/add.png"><img src="docs/screenshots/add.png" width="248" alt="Creating a recurring task with type and category"></a>
  <a href="docs/screenshots/edit.png"><img src="docs/screenshots/edit.png" width="248" alt="Editing the wake-up time and essential flag"></a>
</p>

**Today** lists a default 20-activity routine from waking up to bedtime. The next scheduled activity appears above the list. Tap **Add** to create a recurring task. Choose a category, report type, time and target where applicable. Turn on **Essential** for activities required for tree growth.

Tap the sliders on a row to change the routine. Edits apply to today and future dates, and earlier daily snapshots keep their recorded values. A task can be removed while it has no report if another essential task remains. Keep at least one essential activity.

### Report actual results

Tap the task itself to report progress. **Save** updates the current day's record. For measured tasks, enter the **cumulative daily total**. If you have already logged 20 minutes and do another 10, enter 30. Replacing the report avoids counting the first 20 twice.

<p>
  <a href="docs/screenshots/clock.png"><img src="docs/screenshots/clock.png" width="248" alt="Wake-up report with recorded time"></a>
  <a href="docs/screenshots/time.png"><img src="docs/screenshots/time.png" width="248" alt="Clock picker for actual time"></a>
  <a href="docs/screenshots/water.png"><img src="docs/screenshots/water.png" width="248" alt="Water total with 150, 250 and 500 ml shortcuts"></a>
</p>

- **Wake-up and sleep** require an actual time. The record keeps the scheduled time for comparison. A late report still receives completion credit.
- **Water** accepts a total in millilitres. Tap a shortcut to add to the value displayed before saving. Targets can be edited for your own routine.

<p>
  <a href="docs/screenshots/exercise.png"><img src="docs/screenshots/exercise.png" width="248" alt="Workout duration and activity description"></a>
  <a href="docs/screenshots/steps.png"><img src="docs/screenshots/steps.png" width="248" alt="Manual step count against a daily goal"></a>
  <a href="docs/screenshots/meal.png"><img src="docs/screenshots/meal.png" width="248" alt="Meal description"></a>
</p>

- **Exercise, study and meditation** use minutes and an optional description. **Walking** records manually entered steps and an optional note. No wearable or pedometer is required.
- **Meals** record what you ate. These entries are descriptive and do not calculate nutrients or calories.

<p>
  <a href="docs/screenshots/reading.png"><img src="docs/screenshots/reading.png" width="248" alt="Book, minutes, pages and learning notes"></a>
  <a href="docs/screenshots/kindness.png"><img src="docs/screenshots/kindness.png" width="248" alt="Practical character challenge and written report"></a>
</p>

- **Reading** requires a title, pages, minutes and a takeaway. The time target determines whether the report is partial or complete.
- **Daily kindness** shows the day's principle and challenge. Enter a short description of what you did. Other note-based activities use the same written report flow.

### Handle unfinished activities

<p>
  <a href="docs/screenshots/status.png"><img src="docs/screenshots/status.png" width="248" alt="Report menu with postpone, skip and not completed"></a>
  <a href="docs/screenshots/skip.png"><img src="docs/screenshots/skip.png" width="248" alt="Skip form requiring an explanation"></a>
</p>

| Outcome | What happens |
| --- | --- |
| Pending | No report has been saved. |
| Done | The report is complete and any numeric target has been reached. Counts toward the profile. |
| Partial | A positive total below the target earns proportional score credit. |
| Postponed | Requests a reminder 15 minutes later when alerts are enabled. |
| Skipped | Requires a reason and earns no completion credit. |
| Not completed | Records a missed activity explicitly. |

Android uses local alarms. Battery management may delay delivery. Tapping a reminder opens the relevant activity after sign-in. Reports from midnight through 3:59 AM belong to the preceding routine date.

## Journal

<p>
  <a href="docs/screenshots/journal.png"><img src="docs/screenshots/journal.png" width="248" alt="Daily principle and reflection topics"></a>
  <a href="docs/screenshots/reflection.png"><img src="docs/screenshots/reflection.png" width="248" alt="Evening reflection editor"></a>
  <a href="docs/screenshots/plans.png"><img src="docs/screenshots/plans.png" width="248" alt="Reading list, learning roadmap and monthly goals"></a>
</p>

**Journal** rotates through 14 character principles inspired by Shri Ram. Each includes one practical challenge. Tap **Reflect on today** to record what happened, or edit any daily topic such as gratitude, anger, spending, screen time, meals or tomorrow's priorities.

Daily entries stay with the routine date. **Personal plans** keeps a book list and learning roadmap across days, plus a separate goal entry for each month. Spending and screen time are entered manually. Open **Progress → Daily records** to revisit earlier entries.

## Progress

<p>
  <a href="docs/screenshots/pie.png"><img src="docs/screenshots/pie.png" width="248" alt="Task outcome pie chart with selectable legend"></a>
  <a href="docs/screenshots/bar.png"><img src="docs/screenshots/bar.png" width="248" alt="Completion percentages by category"></a>
  <a href="docs/screenshots/categories.png"><img src="docs/screenshots/categories.png" width="248" alt="Growth milestones and dated daily scores"></a>
</p>

Choose **7, 30 or 90 days**. The average uses recorded days in the selected window. Missing dates interrupt streaks and are excluded from the average. A recorded day with no completions contributes a zero.

| View | Interaction | How to read it |
| --- | --- | --- |
| Trend | Drag across the line or tap a point. | Inspect the selected date and score. The change compares the first and last recorded dates in percentage points. |
| Pie | Tap a slice or legend item. | See task counts by outcome across the entire window, including pending reports. |
| Bar | Select a column or its label. | Compare average completion across the six activity categories. |

<p>
  <a href="docs/screenshots/history.png"><img src="docs/screenshots/history.png" width="248" alt="Expanded day with actual times, totals and notes"></a>
</p>

**Daily records** expands each date into scheduled times, outcomes, actual results and journal entries. A 50% reading report and a finished workout can both contribute to the score, even though only the workout advances the daily profile.

### How the score works

Each completed task contributes 1, each partial report contributes actual divided by target, and all other outcomes contribute 0. The app averages these fractions inside each category, applies the weights below and rounds to a whole percentage. Categories with no scheduled tasks are excluded and the remaining weights are normalized.

| Fitness and food | Learning | Responsibilities | Mind and spirit | Character | Recovery |
| --- | --- | --- | --- | --- | --- |
| 20% | 20% | 20% | 15% | 15% | 10% |

## Mentor

<p>
  <a href="docs/screenshots/mentor.png"><img src="docs/screenshots/mentor.png" width="248" alt="Offline suggestion and optional AI controls"></a>
  <a href="docs/screenshots/preferences.png"><img src="docs/screenshots/preferences.png" width="248" alt="Reminder switch and profile preferences"></a>
  <a href="docs/screenshots/endpoint.png"><img src="docs/screenshots/endpoint.png" width="248" alt="HTTPS endpoint editor"></a>
</p>

**Daily mentor** prioritizes unfinished essentials and suggests an action based on the task category. Tap **Record progress** to open its report. The bell in the top bar opens this tab. The offline suggestions work without an account on a remote service.

**AI reflection** is optional. Enter a trusted HTTPS chat-completions proxy in `url` and a model identifier in `model`. **Ask AI** sends category indices, completion percentages and recent scores. The prompt excludes journal text and titles. The proxy must accept a JSON POST with `model` and `messages` and return text at `choices[0].message.content`. Keep provider secrets on your server. No hosted model or server credentials are bundled.

## Profile

<p>
  <a href="docs/screenshots/forms.png"><img src="docs/screenshots/forms.png" width="248" alt="Nine Goku forms, unlock counts and lifetime growth"></a>
</p>

Use **Daily minimum** to choose 5–100% of the routine in five-point increments. The target rounds up to a whole number of tasks. The eight unlocks divide that target into equal steps, also rounded up. Small routines can unlock several forms at once. Changes to the target, routine or reports recalculate the form immediately.

For **20 tasks at 80%**, the daily target is **16 completed tasks**.

| Completed | Form | Completed | Form |
| ---: | --- | ---: | --- |
| 0 | Normal Goku | 10 | Super Saiyan God |
| 2 | Super Saiyan | 12 | Super Saiyan Blue |
| 4 | Super Saiyan 2 | 14 | Ultra Instinct Sign |
| 6 | Super Saiyan 3 | 16 | Mastered Ultra Instinct |
| 8 | Super Saiyan 4 | | |

**Tree growth** is independent of this target. Complete every essential task to earn one growth day. Growth pauses on a missed day. Previous growth days remain. The seed becomes a sprout at 1 day, a tree at 7, a fruit tree at 30 and a garden at 90. The lifetime counter continues after that, with one growth year per 365 qualifying days.

## Backup and restore

<p>
  <a href="docs/screenshots/drive.png"><img src="docs/screenshots/drive.png" width="248" alt="Excel backup actions and account label"></a>
  <a href="docs/screenshots/email.png"><img src="docs/screenshots/email.png" width="248" alt="Drive email entry"></a>
  <a href="docs/screenshots/restore.png"><img src="docs/screenshots/restore.png" width="248" alt="Confirmation before replacing local data"></a>
</p>

### Link a Google Drive workbook

1. Sign into Google Drive on the Android device. Open **Profile → Drive & Excel → Add Drive email** and enter the address you plan to use.
2. Tap **Link workbook**. In Android's document picker, select **Drive**, check the account, choose a private folder and save. A writable local folder can also be used.
3. Save a report. The app updates SQLite and regenerates the Excel workbook. With a linked destination it also writes to the selected document. **Sync now** requests another write. **Disconnect** stops future writes to that file.
4. Check the file in Drive before relying on a backup. The displayed write time confirms the provider accepted the file. The provider controls cloud upload timing. Failed linked writes retry while the app is running.

The email is a label and a restore check. The account chosen in the Android picker determines file ownership. This is a one-way export with manual restore. Edits made in Excel or on another device do not merge into the app.

### Keep a recovery copy

**Back up** creates a separate timestamped workbook. Keep an original, unedited copy outside app storage before uninstalling or changing phones. The workbook contains readable personal data, including journal entries. Avoid shared folders and public repositories.

**Restore** checks the embedded data and checksum. A configured email must match. Review the account and day count before confirming replacement of local records. Restore disconnects automatic export and retains the device's current AI endpoint configuration. Verify the restored dates and relink a new workbook. Converting to Google Sheets or resaving in a spreadsheet editor may remove the embedded recovery data.

| Excel sheet | Contents |
| --- | --- |
| Dashboard | Native line, pie and column charts covering all recorded days |
| Daily | Date, score, completed tasks, growth, form and target |
| Activities | Scheduled and actual values, units, status, notes, books, reasons and postponements |
| Journal | Daily reflections and longer-term plans |
| Status | Totals by outcome |
| Categories | Completion percentages by category |
| Profile | Account label, display name and preferences |
| Routine | Current schedule, targets, types and essential flags |

## Developer guide

| File | Responsibility |
| --- | --- |
| [lib/main.dart](lib/main.dart) | Routine state, navigation, reporting, scoring, growth and backup flow |
| [lib/insights.dart](lib/insights.dart) | Login, touch interaction and chart painting |
| [lib/workbook.dart](lib/workbook.dart) | Excel package, chart references and recovery validation |
| [MainActivity.kt](android/app/src/main/kotlin/in/jfitness/j_fitness/MainActivity.kt) | Android method channel, password verification, SQLite, alarms, notifications and document access |
| [test](test) | Scoring, rollover, unlocks, UI interactions and backup round-trip checks |
| [tool/screenshots.dart](tool/screenshots.dart) | Flutter widget captures with a synthetic database and simulated platform calls |

### Verify and build

```sh
flutter test
flutter analyze
flutter build apk --debug
```

For the gallery, set `FLUTTER_ROOT` to the Flutter SDK directory containing `bin`. From the repository root run `flutter test tool/screenshots.dart`. The capture test loads SDK fonts and writes PNGs to [docs/screenshots](docs/screenshots). It uses simulated Android responses. Test real notification delivery, file access and Drive upload on a signed-in Android device.

### Release signing

For a signed build, place your own keystore at `signing/release.jks` with alias `fitness`. The build reads the shared key and store password from `signing/password`. Keep both files private and backed up separately. Without those files the production signing configuration is omitted. Run `flutter build apk --release` and inspect `build/app/outputs/flutter-apk/`. Verify the APK signature before distributing it.

The Android application ID is `in.jfitness.j_fitness`. Updates require the same signing identity and an increased build number in [pubspec.yaml](pubspec.yaml). A build signed with a different key cannot update an existing installation in place. Export a recovery copy before replacing an installation.
