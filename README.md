# Parayanam Reading Management App

A cross-platform Flutter application for coordinating **Srimad Bhagavata Saptaham** group parayanam sessions (with multi-book support for future **Ramayanam** and **Sivapuranam** schedules). Optimized for **Android tablets**, **Android phones**, **Linux desktop**, and **Web**, with 100% offline local persistence.

---

## Core Features

### 1. Security & Access Control (`PinLockScreen`)
- **4-Digit PIN Number Lock**: Local `bcrypt`-hashed 4-digit PIN (offloaded to a background isolate via `compute()`) with first-time coordinator setup and quick daily numpad unlock.
- **Optional One-Time Organizer Activation Secret**: Build-time SHA-256 secret gate (`ENABLE_ACTIVATION_GATE` + `APP_ACTIVATION_HASH`) to protect distributed APKs from unauthorized installs. Permanently displays *"Unable to launch app"* after 3 invalid activation attempts. Can be disabled per build via `--dart-define=ENABLE_ACTIVATION_GATE=false` or the GitHub Actions manual dispatch toggle.
- **Manual Lock & PIN Change**: Change PIN or immediately lock the app from **Settings**.

### 2. Calendar Sessions (`SessionsScreen` & `CreateSessionScreen`)
- Interactive monthly calendar with color-coded session markers (`Active`, `Upcoming`, `Completed`).
- Tapping a date on the calendar before tapping **New Session** auto-populates the Start and End dates (7 days for Bhagavatam).
- **Optional Separate Mahatmyam Eve (`Day 0`)**: Schedules the 6 Bhagavata Mahatmyam chapters (504 slokas) on the previous evening (`startDate - 1 day`) with multi-Adhyayam bulk assignment.
- **45 Important Adhyayams (Sponsor Auto-Assignment)**: Optionally pre-assigns the 45 canonical important chapters (e.g., *Kunthi Stuthi*, *Bheeshma Stuthi*, *Narayana Kavacham*, *Gajendra Moksham*, *Gopika Geetham*, *Rukmini Vivaham*) to the event Sponsor, editable per day via **Change Day Sponsor**.
- **Snapshotted Category Ranges**: Active sloka capacity ranges from **Settings** are snapshotted into each session at creation time so later global changes never alter existing sessions.

### 3. Day Planning & Session-Wide Search (`DayPlanningScreen`)
- Lists **Mahatmyam Eve** (if enabled) + **Days 1–7** with effective Adhyayam/sloka progress bars, waitlist counts, per-day sponsor counts, and carry-forward badges (`carried in` / `carried forward`).
- **Session-Wide Search**: Find any assigned or waitlisted reader across all days and jump directly to their day.
- **Mark Day as Done**: Prompts to carry forward remaining open Adhyayams before marking a day completed (read-only).
- **Full-Session CSV Export**: Export all days into a single UTF-8 (with BOM) RFC 4180 CSV file.

### 4. Day Workspace & Reader Assignment (`ReaderAssignmentScreen`)
- **Canonical Saptaham Schedule**: Atomic **1 Reader = 1 Adhyayam** across **335 Adhyayams / 14,099 slokas** (plus 6 Mahatmyam Adhyayams / 504 slokas when enabled).
- **Capacity-Based Auto-Suggestion**: Default Bhagavatam sloka bands (editable in **Settings**):
  - **Category A**: `50+ slokas` (Green)
  - **Category B**: `40–49 slokas` (Blue)
  - **Category C**: `30–39 slokas` (Orange)
  - **Category D**: `<30 slokas` (Red)
  - Selecting a category suggests the first unassigned matching Adhyayam in reading order (with nearest-sloka fallback and manual override).
- **Rightmost Vertical Timeline Ruler (`6 AM – 12 PM`)**: Continuous scroll-synced ruler rail along the right edge of Days 1–7 displaying `6 AM` start, sloka-weighted `:30` mid-hour graduations, and bold `7 AM`–`12 PM` target milestones (`7 AM`–`9 AM` + `After 9 AM` on Day 7; automatically omitted on Mahatmyam Eve).
- **Direct Edit & Waitlist Promotion/Swap**: Tap **Edit** on any assigned row to rename, change capacity/Sponsor flag, or 1-tap swap with a waitlisted reader. Queue extra readers via the **Waitlist** chip inside **Add Reader** or the **Waitlist** tab, and promote them in 1 tap when a reader backs out.
- **Session-Scoped Saved Reader Autocomplete**: Automatically remembers assigned readers (name + last category) across days of a session for fast type-ahead pill selection.
- **End-of-Day Carry Forward (Whole & Partial Slokas)**: Carry unfinished whole Adhyayams or split a partially read Adhyayam at the last completed sloka to the next day, with 1-tap **Undo** and multi-day chaining support.
- **Responsive Tablet & Phone Layouts**: Two-pane layout at `>= 1080dp` (landscape tablet / desktop) and breathable single-pane layout with top bordered **Add Reader** button on phones and portrait tablets.
- **Day AppBar (`Search` + `⋮` More)**: Inline day search plus `⋮` menu containing **Export Day CSV** (available in active and read-only modes), **Change Day Sponsor**, **Carry Forward Unfinished**, **Saved Readers**, **Add to Waitlist**, and **Clear All Readers**.

---

## Development & Running Locally

### Prerequisites
- Flutter SDK (`stable` channel, Dart 3.9+)
- **Linux desktop**: install GTK 3 development headers before building:
  ```bash
  sudo apt install -y libgtk-3-dev
  ```

### Run Commands
```bash
flutter pub get

# Linux desktop
flutter run -d linux

# Android device / emulator
flutter run

# Web (Chrome)
flutter run -d chrome

# Optional: run locally without PIN lock during development
flutter run -d linux --dart-define=ENABLE_PIN_LOCK=false

# Optional: test Organizer Secret activation gate locally
flutter run -d linux \
  --dart-define=ENABLE_ACTIVATION_GATE=true \
  --dart-define=APP_ACTIVATION_CODE=MY-LOCAL-SECRET
```

### Verification & Tests
```bash
flutter analyze --no-pub
flutter test --no-pub
```

---

## Building Release APKs & CI

Release builds use `--split-per-abi` to generate smaller per-architecture APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64`).

```bash
# Unprotected APK (PIN lock only, no Organizer Secret gate)
flutter build apk --release --split-per-abi \
  --dart-define=ENABLE_ACTIVATION_GATE=false

# Protected APK (PIN lock + Organizer Secret gate)
HASH=$(printf '%s' "YOUR-ORGANIZER-SECRET" | sha256sum | awk '{print $1}')
flutter build apk --release --split-per-abi \
  --dart-define=ENABLE_ACTIVATION_GATE=true \
  --dart-define=APP_ACTIVATION_HASH="$HASH"
```

### GitHub Actions (`.github/workflows/dart.yml`)
- Runs `flutter analyze`, `flutter test`, and builds split-per-ABI APKs on pushes/PRs to `main` and `v*` tags.
- Configure repository secret `APP_ACTIVATION_CODE` to embed the SHA-256 activation hash in protected builds.
- Trigger **Actions → Flutter CI → Run workflow** with `enable_activation_gate` checked (`true`) or unchecked (`false`) to build protected or open APKs on demand.

---

## Architecture Overview

See [ARCHITECTURE.md](ARCHITECTURE.md) for the current module layout, local `SharedPreferences` schema, schedule overlay model, and security design.
