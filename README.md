<div align="center">

# Mac Explorer

**A native macOS file manager with the Windows Explorer experience, and up to four panes.**

![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-blue)
![Swift](https://img.shields.io/badge/Swift-AppKit-orange)
![Dependencies](https://img.shields.io/badge/dependencies-none-brightgreen)

[Features](#features) · [Installation](#installation) · [Shortcuts](#keyboard-shortcuts) · [File safety](#file-safety) · [Development](#development)

</div>

---

## Why Mac Explorer?

If you moved from Windows to a Mac, you may miss an address bar you can type in,
Cut and Paste for files, and Backspace to go back. Mac Explorer brings those to macOS in a fast,
native app with a frosted glass design.

## Features

### Multiple panes and tabs
- One to four panes: single, side by side, stacked or a 2×2 grid, with resizable dividers
- Each pane has its own tabs, address bar, history and sorting
- Copy or move files straight to the other pane

### Familiar navigation
- Back, Forward and Up
- Breadcrumb address bar that you can click or type into
- Sidebar with drives and your favourite folders

### Views
- Extra large, large, medium and small icons, list, details and Finder-style columns
- Columns view groups files by size when sorted by size
- Previews for pictures, PDFs and other documents in the larger icon views
- Sort by name, date modified, type or size, newest first by default
- Separate zoom level for every tab
- Compress to ZIP and Extract ZIP from the right-click menu
- Colored folders: right-click a folder → Folder Color

### File management
- Cut, copy, paste, rename, Trash and permanent delete
- New folder and new file (blank, `.txt`, `.php`, `.html`)
- Drag and drop: moves within a drive, copies between drives, Option forces a copy
- Undo for move, rename and Trash
- Copy Path and Open in Terminal from the right-click menu

### Comfort
- Folders refresh automatically when their contents change
- Stays responsive in folders with thousands of items
- Layout, tabs, views and zoom are restored when you reopen the app

## Installation

**Requirements:** macOS 14 or later, and Xcode or the Command Line Tools.

Install the Command Line Tools if you don't have them:

```bash
xcode-select --install
```

Clone the repository:

```bash
git clone https://github.com/hamza-siddique1/mac-os-finder-v2.git
```

Build and launch:

```bash
cd mac-os-finder-v2 && scripts/run.sh
```

The app is created at `build/Mac Explorer.app`. Drag it into your Applications folder to keep it.

### Full Disk Access

macOS protects some folders, such as Mail and Safari data. To browse them:

1. Open **System Settings → Privacy & Security → Full Disk Access**.
2. Add the app.
3. Quit and reopen it.

The build is signed ad hoc by default, so macOS may forget this permission after a rebuild.
To keep it, create a "Code Signing" certificate in Keychain Access
(Certificate Assistant → Create a Certificate) and build with:

```bash
SIGN_IDENTITY="Your Certificate Name" scripts/build-app.sh
```

## Keyboard shortcuts

### Files

| Shortcut | Action |
|---|---|
| `Enter` | Open |
| `F2` | Rename |
| `⌘X` `⌘C` `⌘V` | Cut, copy, paste |
| `⌘Delete` or `Forward Delete` | Move to Trash |
| `⇧⌘Delete` | Delete permanently (asks first) |
| `⌘Z` | Undo move, rename or Trash |
| `⇧⌘N` | New folder |

### Navigation

| Shortcut | Action |
|---|---|
| `Backspace` or `⌘[` | Back |
| `⌘]` | Forward |
| `⌘↑` | Up one folder |
| `⌘L` | Edit the address |
| `F5` or `⌘R` | Refresh |

### Tabs and panes

| Shortcut | Action |
|---|---|
| `⌘T` | New tab |
| `⌘W` | Close tab, or the pane if it is the last tab |
| `⌃Tab` / `⌃⇧Tab` | Next / previous tab |
| `⌘1` to `⌘4` | Switch pane |
| `Tab` / `⇧Tab` | Next / previous pane |
| `⇧⌘D` | Split side by side |

### View

| Shortcut | Action |
|---|---|
| `⌃⇧1` to `⌃⇧7` | Extra large, large, medium, small icons, list, details, columns |
| `⌃+` / `⌃−` (or `⌘`) | Zoom the current tab in or out |
| `⌃0` | Normal size |
| `⇧⌘.` | Show hidden files |
| `⌥⌘S` | Show or hide the sidebar |

`F2` and `F5` need the `Fn` key on most Mac keyboards. While you are typing in a text field,
these keys edit text as usual.

## File safety

Your files come first:

- **No silent overwrites.** You choose Replace, Skip or Keep Both. Replaced items go to the Trash.
- **Cut is safe.** Files stay where they are until Paste succeeds.
- **No half-written copies.** Files are copied under a temporary name and put in place only when complete.
- **Careful moves between drives.** The original is deleted only after the copy has been checked.
- **No folder into itself.** Such moves and copies are blocked.
- **Safe undo.** Undo never overwrites anything.
- **You stay in control.** Long operations show progress with a Cancel button.

## Development

Written in Swift with AppKit, with no third-party dependencies.

| Folder | Contents |
|---|---|
| `Sources/ExplorerCore` | File operations, browsing and saved state. No UI code. |
| `Sources/THExplorer` | The AppKit app |
| `Tests/ExplorerCoreTests` | Unit tests |
| `scripts` | Build, run and test scripts |

Run the tests (they only touch temporary folders):

```bash
scripts/test.sh
```

Build without launching:

```bash
scripts/build-app.sh
```

Settings, favourites and window state are stored in `~/Library/Application Support/TH Explorer`.

## Roadmap

- Search with filters
- Zip and unzip
- Preview pane

---

<div align="center">
<sub>Mac Explorer is an independent project and is not affiliated with Apple or Microsoft.</sub>
</div>
