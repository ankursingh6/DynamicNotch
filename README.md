# DynamicNotch — Production Native macOS Dynamic Island Productivity App

DynamicNotch is an original, production-quality native macOS application inspired by the interaction model of NotchNook and the iPhone Dynamic Island. Built with **Swift 6 (strict concurrency)**, **SwiftUI**, **AppKit**, and **SwiftData**, it transforms the MacBook notch into an animated productivity hub that stays unobtrusive when idle and smoothly springs open into an interactive workspace.

---

## Download & Install (macOS DMG)

**Website:** https://ankursingh.dev/DynamicNotch/

1. Download **`DynamicNotch-1.0.0.dmg`** from the [**Download Page**](https://ankursingh.dev/DynamicNotch/) or [**GitHub Releases**](https://github.com/ankursingh6/DynamicNotch/releases/latest) (Universal binary for **Apple Silicon & Intel**, macOS 14.0+).
2. Open the `.dmg` and drag **DynamicNotch.app** into your **Applications** folder.
3. Open **DynamicNotch** from **Applications** (if macOS Gatekeeper asks on first launch because this open-source build is ad-hoc signed, **Right-click → Open** on `DynamicNotch.app` in Applications, or run `xattr -cr /Applications/DynamicNotch.app` once in Terminal).

> **Build DMG locally:** `./scripts/create_dmg.sh`

---

## Architecture & Modular Design

The codebase is split into 12 decoupled Swift Package modules following unidirectional state flow and protocol-driven extension:

```
Sources/
├── DynamicNotch/           # Executable entry point (@main, NSApplicationDelegateAdaptor, Info.plist)
├── AppCore/                # Central AppCoordinator, AppDelegate, and Menu Bar management
├── DesignSystem/           # Design tokens: Color, Spacing, Typography, Spring animations
├── NotchWindow/            # NSPanel level floating window, NotchGeometry, and NotchStateMachine
├── FeatureRegistry/        # FeatureModule protocol, AnyFeatureModule type erasure, and registry
├── MediaFeature/           # NowPlaying & MediaPlayer integration with Apple Music/Spotify fallbacks
├── CalendarFeature/        # EventKit calendar integration with countdowns & direct meeting join
├── NotesFeature/           # SwiftData-backed notes with search, pinning, and live autosaving
├── TasksFeature/           # SwiftData-backed tasks with checkboxes, starring, and archiving
├── TimerFeature/           # ContinuousClock countdowns, stopwatch, and 25m/5m Pomodoro cycles
├── TrayFeature/            # Drag-and-drop file shelf using security-scoped URL bookmarks
├── MirrorFeature/          # Zero-leak AVFoundation camera mirror with instant resource cleanup
├── SystemActivities/       # Battery level/state (IOKit) & Bluetooth device monitoring
├── Settings/               # Multi-section macOS settings window & persistent user preferences
├── Persistence/            # Central SwiftData container for NoteModel, TaskModel, TrayItem, TimerPreset
├── Notifications/          # Unified UserNotifications scheduling manager
└── Diagnostics/            # Structured, privacy-conscious OSLog logger (AppLogger)
```

---

## Main Notch Interface & Geometry

- **Non-Activating Panel (`NotchPanel`)**: Uses `NSPanel` with `.nonactivatingPanel` and `level = .statusBar` so interacting with the notch never steals keyboard or window focus from underlying apps.
- **Auto Layout Loop Immunity**: Uses a fixed-size canvas with `NSHostingView.sizingOptions = []` and override `setContentSize` no-op. The SwiftUI pill animates smoothly inside the transparent canvas without triggering window constraint recalculations.
- **Display Geometry Detection (`NotchGeometry`)**: Accurately computes physical notch dimensions using `NSScreen.safeAreaInsets.top > 0` on M-series MacBooks. On notchless or external monitors, it displays an unobtrusive virtual pill handle centered at the top of the display.
- **Physics-Based Spring Animations**: Fluid spring responses (`response: 0.42`, `dampingFraction: 0.72`) with automatic fallback to linear transitions when `accessibilityReduceMotion` is enabled.
- **Multi-Display & Sleep/Wake Resilience**: Subscribes to `NSApplication.didChangeScreenParametersNotification`, `NSWorkspace.willSleepNotification`, and `NSWorkspace.didWakeNotification` to immediately adapt geometry and prevent stuck states.

---

## State Machine

```
              ┌───────────────┐
              │   COLLAPSED   │ ◄──────────────────────────────┐
              └───────┬───────┘                                │
         hoverIn │     ▲ hoverOut                              │
                 ▼     │                                       │
              ┌────────┴──────┐                                │
              │    HOVERED    │                                │
              └───────┬───────┘                                │
      userExpand │                                             │
                 ▼                                             │
              ┌───────────────┐                                │
              │   EXPANDING   │                                │
              └───────┬───────┘                                │
        doneAnim │                                             │
                 ▼                                             │
              ┌───────────────┐                                │
              │   EXPANDED    │                                │
              └───────┬───────┘                                │
    userCollapse │                                             │
                 ▼                                             │
              ┌───────────────┐                                │
              │  COLLAPSING   │ ───────────────────────────────┘
              └───────────────┘
```

The state machine strictly validates state transitions to eliminate animation conflicts, stuck overlays, or duplicate panels.

---

## Required Feature Modules

### 1. Media Player (`MediaFeature`)
- Live detection of now-playing sessions via `MPNowPlayingInfoCenter`.
- Fallback integration for Apple Music and Spotify.
- Album art, track title, artist, seekable progress bar, and hover-reactive transport controls (Previous, Play/Pause, Next).
- Collapsed notch displays an active equalizer bar animation and song title.

### 2. Calendar (`CalendarFeature`)
- Requests calendar permissions through EventKit (`requestFullAccessToEvents`).
- Groups events into All-Day and chronological upcoming events for the current day.
- Displays calendar dot colors, time ranges, locations, and countdowns.
- Automatic extraction and direct "Join" button for Zoom, Google Meet, Microsoft Teams, and Webex links.

### 3. Notes (`NotesFeature`)
- Markdown-ready fast notes powered by local SwiftData persistence.
- Split-panel view with real-time search, pin-to-top toggles, and deletion.
- Automatic background debounced autosave (300ms) to ensure zero data loss.

### 4. Tasks (`TasksFeature`)
- Quick task entry by pressing Return.
- Checkbox toggle, star priority marking, and archived task disclosure section.
- Instantly saved and synced via SwiftData.

### 5. Timer, Stopwatch & Pomodoro (`TimerFeature`)
- Monotonic timing driven by `ContinuousClock`—immune to system clock skew.
- Wake recovery: fire times are persisted in UserDefaults so timers stay strictly accurate across sleep and wake cycles.
- Quick presets (1m, 5m, 10m, 15m, 25m, 45m), standalone stopwatch, and automated 25m work / 5m break Pomodoro cycles.
- Compact view shows live countdown in the collapsed notch.

### 6. File Tray (`TrayFeature`)
- Universal drop target accepting files, folders, and documents dragged from Finder or other applications.
- Generates security-scoped URL bookmarks to retain file access across app restarts.
- Displays macOS system icons via `NSWorkspace`, filename truncation, and file size formatting.
- Drag items *out* of the tray into any external application via `NSItemProvider`.
- Context menu to Open, Reveal in Finder, or Remove.

### 7. Camera Mirror (`MirrorFeature`)
- Live camera preview via `AVCaptureSession` and `AVCaptureVideoPreviewLayer`.
- Horizontal mirror flip toggle.
- **Zero-Resource-Leak Guarantee**: Hardware camera session is strictly created upon activation and explicitly torn down and stopped the instant the notch collapses or switches features.

### 8. System Activities (`SystemActivities`)
- **Battery Monitor**: Uses public `IOKit.ps` APIs to track battery percentage and AC charging state; dispatches low-battery system notifications when crossing 20%.
- **Bluetooth Monitor**: Queries connected accessories via `IOBluetoothDevice`.

### 9. Settings Window (`Settings`)
- Dedicated multi-section settings panel (General, Appearance, Gestures, Media, Calendar, Notes/Tasks, Timer, File Tray, Camera, Activities, Privacy).
- Configurable launch at login using Apple's modern `SMAppService`.

---

## Build & Test Instructions

### Requirements
- macOS 14.0 or later (Sonoma / Sequoia)
- Xcode 15 or later / Command Line Tools with Swift 6.0 toolchain

### Build via Terminal
```bash
# Debug build
swift build

# Release build
swift build -c release

# Run all 16 automated test suites
swift test
```

### Launch the Application
```bash
# Run executable
./.build/release/DynamicNotch
```
When launched, DynamicNotch will appear as a menu bar item (recording icon) and dockless floating panel anchored over the notch. Click the menu bar icon or press `Cmd+N` to toggle the notch panel.

---

## Automated Test Suites

16 automated unit and integration tests covering:
- `NotchWindowTests`: State machine transitions, cycle integrity, invalid transition rejection, display geometry calculations.
- `TimerFeatureTests`: Monotonic countdown, stopwatch, pause/resume, Pomodoro state progression.
- `PersistenceTests`: SwiftData in-memory container initialization, insertion, retrieval, and deletion of Notes, Tasks, and Tray items.
- `NotesFeatureTests`: Note creation, pin sorting, search filtering, and deletion.
- `TasksFeatureTests`: Task creation, completion, starring, archiving, and deletion.
- `CalendarFeatureTests`: Authorization handling and event loading state.

---

## Privacy & Security Manifest

1. **Least-Privilege & Sandboxing**: All user content (Notes, Tasks, Tray metadata) is stored purely locally in the application's SwiftData sandbox. Zero telemetry or network tracking.
2. **Camera**: Camera access is requested only when activating the Mirror tab. Hardware resources are released immediately upon tab switch or collapse.
3. **Calendar**: Read-only access requested via public EventKit APIs.
4. **File Tray**: Employs read-only security-scoped bookmarks without moving or uploading user files.

---

## Release & Notarization Checklist

For independent distribution outside the Mac App Store:

1. **Code Signing**:
   ```bash
   codesign --force --options runtime --sign "Developer ID Application: Your Name (TEAM_ID)" --entitlements DynamicNotch.entitlements .build/release/DynamicNotch
   ```
2. **Package Creation**:
   ```bash
   productbuild --component .build/release/DynamicNotch /Applications DynamicNotch.pkg
   ```
3. **Notarization**:
   ```bash
   xcrun notarytool submit DynamicNotch.pkg --keychain-profile "notary-profile" --wait
   xcrun stapler staple DynamicNotch.pkg
   ```
4. **Clean Machine Verification**:
   ```bash
   spctl -a -vvv -t install DynamicNotch.pkg
   ```
