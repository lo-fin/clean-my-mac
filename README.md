# Mac Cleaner

[![Release](https://img.shields.io/github/v/release/lo-fin/clean-my-mac?style=flat-square)](https://github.com/lo-fin/clean-my-mac/releases/latest)
[![Platform](https://img.shields.io/badge/macOS-13%2B-blue?style=flat-square)](https://github.com/lo-fin/clean-my-mac)
[![Arch](https://img.shields.io/badge/arch-Apple%20Silicon%20%26%20Intel-brightgreen?style=flat-square)](https://github.com/lo-fin/clean-my-mac/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-5.10%20%7C%20SwiftUI-orange?style=flat-square)](https://www.swift.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow?style=flat-square)](LICENSE)

A lightweight, native **SwiftUI** disk cleaner, app uninstaller, and folder space analyzer for **macOS 13 (Ventura) and later**. Zero third-party dependencies, built as a Universal Binary (`arm64` + `x86_64`).

---

## Features

### 1. System Junk Cleaner
Scan common cache and temporary locations, inspect **individual subfolders** with exact sizes, and choose exactly what to remove:
- **Application Caches** (`~/Library/Caches`)
- **Logs** (`~/Library/Logs`)
- **Xcode DerivedData**, **Archives**, **Simulator Caches**, and **iOS/watchOS/tvOS/visionOS Device Support**
- **Developer Tool Caches** (`~/.npm`, `~/.gradle/caches`, `~/.cache`, `~/.pub-cache`, `~/.cocoapods/repos`)
- **Saved Application State** (`~/Library/Saved Application State`)
- **Downloads** (`~/Downloads`) & **Trash** (`~/.Trash`)

### 2. App Uninstaller
- Lists installed apps from `/Applications` and `~/Applications` along with their disk usage.
- Detects related leftover files across `Application Support`, `Caches`, `Preferences`, `Containers`, `Group Containers`, `Saved Application State`, `Logs`, `HTTPStorages`, `WebKit`, `Cookies`, `LaunchAgents`, `LaunchDaemons`, and `PrivilegedHelperTools`.
- Supports selective component removal or batch uninstalling multiple apps at once.
- Automatically quits running apps before uninstalling and protects system apps from removal.

### 3. Folder Space Analyzer
- Browse any directory on your Mac, sorted by size, to quickly spot large files and folders.
- Select and clean items directly from the explorer view.

---

## Safety First

- **Trash by default**: Deleted items are moved to macOS Trash so they can be restored. Permanent deletion is strictly opt-in.
- **Confirmation prompts**: Every cleanup action requires explicit confirmation.
- **Protected paths**: Critical system and user directories (`/System`, `/usr`, `/Library`, `~/.ssh`, `~/Library/Keychains`, the app itself, etc.) are hard-blocked from deletion.
- **On-demand elevation**: Administrator privileges are requested only when removing protected app/system files.

---

## Installation

### Option 1: Download DMG (Recommended)
1. Download the latest Universal `.dmg` from [**GitHub Releases**](https://github.com/lo-fin/clean-my-mac/releases/latest).
2. Open the `.dmg` and drag **Mac Cleaner.app** into **Applications**.
3. Because the release is ad-hoc signed (not notarized with an Apple Developer ID), if macOS Gatekeeper blocks the first launch, run:
   ```bash
   xattr -cr "/Applications/Mac Cleaner.app"
   ```
   Or right-click **Mac Cleaner.app** → **Open**.

### Option 2: Build from Source
Requires **macOS 13+** and **Xcode Command Line Tools** (`swift` 5.10+).

```bash
git clone https://github.com/lo-fin/clean-my-mac.git
cd clean-my-mac

# Build & install directly into /Applications/Mac Cleaner.app and launch
make build-macos-local
```

---

## Permissions

For full scanning coverage (e.g., Trash, Containers, protected Library directories), grant **Full Disk Access**:

**System Settings → Privacy & Security → Full Disk Access → Enable Mac Cleaner**

You can also click the permission button at the bottom of the app's sidebar to jump straight to that settings pane.

---

## Development & Release Commands

```bash
make help               # Show all available Make targets
make app                # Run in debug mode (swift run)
make build              # Build universal build/Mac Cleaner.app (arm64 + x86_64)
make build-dmg          # Package dist/MacCleaner-<version>-macos-universal.dmg + SHA256SUMS.txt
make build-macos-local  # Build, install to /Applications/Mac Cleaner.app, and launch
make clean-build        # Remove .build/, build/, and dist/
make tag-patch          # Bump semver patch tag & push (also: tag-minor, tag-major, tag V=1.0.0)
make release-mac        # Build DMG locally & publish/update GitHub Release via gh CLI
```

---

## Project Structure

```text
.
├── Package.swift                  # Swift Package manifest (macOS 13+, zero external deps)
├── Resources/
│   └── Info.plist                 # App bundle metadata
├── Sources/MacCleaner/
│   ├── MacCleanerApp.swift        # Entry point & NavigationSplitView shell
│   ├── Core/
│   │   ├── FileSystem.swift       # Directory sizing, formatting, Full Disk Access helpers
│   │   ├── Scanners.swift         # Junk categories & app/leftover scanners
│   │   ├── Remover.swift          # Safety path guards, Trash/permanent & admin removal
│   │   └── ViewModels.swift       # ObservableObject state for Junk, Apps, and Explorer
│   └── Views/
│       ├── JunkView.swift         # System junk cleaner UI
│       ├── AppsView.swift         # App uninstaller UI
│       ├── ExplorerView.swift     # Folder space analyzer UI
│       └── Components.swift       # Shared SwiftUI components
├── build-app.sh                   # Universal .app bundle builder & ad-hoc codesign script
├── Makefile                       # Local build, DMG packaging, tagging, and release automation
└── .github/workflows/release.yml  # Automated GitHub Actions release workflow
```

---

## Contributing

Issues and pull requests are welcome! Feel free to open an issue to report bugs, suggest new cache locations, or propose improvements.

## License

Released under the [MIT License](LICENSE).
