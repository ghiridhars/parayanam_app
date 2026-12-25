# Architecture Overview — Parayanam Reading Management App

This document describes the current structure, data model, persistence layout, and security architecture of `parayanam_app` (`package:reader_app`).

---

## 1. High-Level Architecture

The app is an offline-first Flutter application backed by local `SharedPreferences` JSON storage. UI screens coordinate state through `StatefulWidget`s and delegate persistence, validation, scheduling, export, and security logic to pure models and service classes.

```text
lib/
├── main.dart                                   # Entrypoint: PinLockScreen (default) or local coordinator init
├── core/
│   ├── constants/
│   │   ├── app_config.dart                     # Compile-time --dart-define flags (PIN, activation gate)
│   │   ├── app_constants.dart                  # Canonical sloka ranges, colors, bcrypt rounds, limits
│   │   └── storage_keys.dart                   # Centralized SharedPreferences keys
│   ├── errors/exceptions.dart                  # AppException, ValidationException, AuthenticationException, StorageException
│   ├── theme/category_colors.dart              # Category A/B/C/D color palette & hex parser
│   └── utils/
│       ├── app_logger.dart                     # Structured debugPrint logger
│       └── validators.dart                     # Reader name, session name, canonical range validators
├── models/
│   ├── bhagavatam_schedule.dart                # Canonical 335+6 Adhyayam schedule, carry-forward overlay,
│   │                                           # auto-suggestion engine, and TimelineRulerSlot computation
│   ├── book.dart                               # Immutable Book catalog & Book.resolveById
│   ├── carry_forward_record.dart               # Whole & partial-sloka carry-forward record
│   ├── day_configuration.dart                  # Immutable non-canonical day limits (+ copyWith)
│   ├── day_status.dart                         # Per-day completion status & reader count
│   ├── reader.dart                             # Reader assignment model (+ Reader.forAdhyayam factory)
│   ├── reader_category.dart                    # Immutable sloka-range capacity category (+ copyWith)
│   ├── reading_session.dart                    # Session metadata, UTC date helpers, Mahatmyam/Sponsor flags
│   ├── saved_reader.dart                       # Session-scoped reader autocomplete entry
│   ├── user_profile.dart                       # Local coordinator profile
│   └── waitlist_entry.dart                     # Waitlisted reader entry
├── services/
│   ├── data_service.dart                       # SharedPreferences persistence & atomic session workflows
│   ├── csv_export_service.dart                 # RFC 4180 UTF-8 (with BOM) day/session CSV export
│   └── pin_auth_service.dart                   # Organizer Secret activation gate & isolate-offloaded BCrypt PIN
├── screens/
│   ├── pin_lock_screen.dart                    # Activation gate, 4-digit PIN setup, and numpad unlock
│   ├── book_selection_screen.dart              # Active book launcher
│   ├── sessions_screen.dart                    # Calendar view & session details sheet
│   ├── create_session_screen.dart              # Session create/edit, Mahatmyam Eve toggle, Sponsor seeding
│   ├── day_planning_screen.dart                # Day 0–7 overview, Mark Done prompts, session-wide search
│   ├── reader_assignment_screen.dart           # Responsive canonical day workspace (narrow + wide two-pane)
│   └── profile_screen.dart                     # PIN security, Saved Readers manager, & global book settings
└── widgets/
    ├── adhyayam_tile.dart                      # Schedule card composed with rightmost TimelineRulerRail
    ├── assign_reader_form.dart                 # Reader capacity + auto-suggest + Waitlist mode form
    ├── carry_forward_dialog.dart               # Whole Adhyayam & Partial Sloka carry-forward dialog
    ├── category_chip_selector.dart             # Shared category ChoiceChip selector
    ├── legacy_assignment_view.dart             # Counter-based view for future non-canonical books
    ├── mahatmyam_bulk_assign_form.dart         # Multi-Adhyayam assignment form for Mahatmyam Eve
    ├── quick_assign_dialog.dart                # Quick Assign & Direct Edit (+ Waitlist Swap) dialogs
    ├── reader_name_autocomplete_field.dart     # TapRegion-isolated type-ahead pill autocomplete
    ├── timeline_ruler_rail.dart                # CustomPaint vertical 6 AM–12 PM ruler segment
    └── waitlist_panel.dart                     # Waitlist tab list & promotion/add dialogs
```

---

## 2. Canonical Schedule & Overlay Model

- **Immutable Canonical Data (`BhagavatamSchedule`):** Stores the 7-day Srimad Bhagavata Saptaham schedule (335 Adhyayams, 14,099 slokas), 6 Mahatmyam chapters (504 slokas), 45 Important Adhyayams (`importantAdhyayams`), and 39 exact hourly completion checkpoints (`7:00 AM`–`12:00 PM` across Days 1–6; `7:00 AM`–`9:00 AM` on Day 7).
- **Carry-Forward Overlay (`resolveEffectiveSchedule`):** Never mutates canonical data. Overlays `CarryForwardRecord` entries onto canonical days at read time:
  - **Whole Adhyayam carry-forward:** Removes the slot from `fromDay` and prepends a hop-unique slot (`<baseId>__d<toDay>`) on `toDay` with `carriedFromDay` metadata. Supports multi-day chaining (`Day 1 -> 2 -> 3`) and guards against out-of-order Undo.
  - **Partial Sloka split:** Trims `fromDay`'s slot to `startSloka..lastCompleted` (updating any assigned reader's `endLine`/`slokaCount`) and prepends `<baseId>__d<toDay>_<nextStart>_<end>` on `toDay`, suppressing stale hourly target markers on split/carried slots.
- **Vertical Timeline Ruler (`TimelineRulerSlot` & `TimelineRulerRail`):** `SaptahamDaySchedule.buildTimelineRulerSlots()` computes `6 AM` start, sloka-weighted `:30` mid-hour graduations, hourly milestone pills, and compact hour-band fallbacks for isolated filtered rows. `AdhyayamTile` composes the card and ruler via `Stack` + `Positioned(top: 0, bottom: 0)` (avoiding `IntrinsicHeight` in virtualized lists).

---

## 3. Local Storage Schema (`StorageKeys`)

All data is stored locally in `SharedPreferences` as JSON strings or primitives:

| Key Pattern | Scope | Contents |
|---|---|---|
| `app_activated`, `app_activation_blocked`, `app_failed_attempts`, `app_pin_hash` | Device | Activation gate status & BCrypt 4-digit PIN hash |
| `current_user_email`, `users_<email>` | Device | Local coordinator `UserProfile` |
| `sessions` | Device | All `ReadingSession` objects |
| `session_categories_<sessionId>` | Session | Snapshotted `List<ReaderCategory>` |
| `session_day_config_<sessionId>` | Session | Snapshotted `List<DayConfiguration>` |
| `day_statuses_<sessionId>` | Session | `List<DayStatus>` (including `Day 0` when `hasSeparateMahatmyamDay`) |
| `session_readers_<sessionId>` | Session | `List<Reader>` assignments across all days |
| `session_waitlist_<sessionId>` | Session | `List<WaitlistEntry>` |
| `session_saved_readers_<sessionId>` | Session | `List<SavedReader>` autocomplete directory |
| `session_carry_forwards_<sessionId>` | Session | `List<CarryForwardRecord>` |
| `categories_<bookId>`, `day_config_<bookId>`, `readers_<bookId>`, `book_saved_readers_<bookId>`, `current_*_<bookId>` | Book default | Global Settings defaults & legacy non-session state |

Deleting a session (`DataService.deleteReadingSession`) cleans up all session-scoped keys atomically.

---

## 4. Security Model (`PinAuthService`)

1. **Organizer Activation Gate (Optional, Build-Time Flagged):**
   - Controlled by `ENABLE_ACTIVATION_GATE` (default `true`) and `APP_ACTIVATION_HASH` (SHA-256 hex injected in CI from repository secret `APP_ACTIVATION_CODE`).
   - When active and unactivated, `PinLockScreen` requires the Organizer Secret once per installation. After 3 wrong entries, `app_activation_blocked` is persisted and the app permanently shows *"Unable to launch app"*.
2. **4-Digit PIN Number Lock:**
   - Hashed with `BCrypt` (`AppConstants.bcryptWorkFactor` = 12 rounds) on a background isolate via Flutter's `compute()` (with `useIsolate: false` available for `FakeAsync` widget tests).
   - Controlled by `ENABLE_PIN_LOCK` (default `true`).

---

## 5. Testing Strategy (`test/`)

Automated tests cover models, services, widgets, full multi-screen flows, and responsive layout regression checks across 5 viewport/platform profiles (`1280×720` Linux desktop, `800×1280` Android tablet portrait, `1280×800` Android tablet landscape, `360×640` mobile at `1.0x` and `1.3x`, and `320×640` mobile at `1.5x` with keyboard insets).

---

## 6. Known Tech Debt / Next Architectural Pass (Wave 4)

- **Decompose `DataService` (~1,200 LOC):** Extract a shared `JsonPrefsStore` helper and split into focused repositories (`SessionRepository`, `ReaderRepository`, `WaitlistRepository`, `SavedReaderRepository`, `CarryForwardService`).
- **Decompose Large Screens:** Extract `ReaderAssignmentController` (`ChangeNotifier`) and sub-widgets from `reader_assignment_screen.dart` (~2,770 LOC), plus settings/day cards from `profile_screen.dart`, `day_planning_screen.dart`, and `create_session_screen.dart`.
- **Split `bhagavatam_schedule.dart`:** Separate the static canonical dataset, schedule/carry-forward domain service, and UI timeline ruler layout calculator.
- **Direct Unit Tests:** Add dedicated unit tests for `validators.dart`, `category_colors.dart`, `carry_forward_record.dart`, `saved_reader.dart`, and `waitlist_entry.dart`.
