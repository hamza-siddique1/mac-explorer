# Windows Explorer

A native macOS file manager with a Windows Explorer feel. Requires macOS 14 or later.

## Build and run

You need Xcode or the Command Line Tools (`xcode-select --install`). No other dependencies.

```bash
scripts/run.sh        # build and launch
```

```bash
scripts/build-app.sh  # only build "build/Windows Explorer.app"
```

```bash
scripts/test.sh       # run the tests (they only touch temporary folders)
```

## Full Disk Access

macOS protects some folders (Mail, Safari data, other apps' data). To browse them, open
System Settings → Privacy & Security → Full Disk Access, add `build/Windows Explorer.app`, and reopen it.

The build is signed ad hoc by default, so macOS may forget this permission after a rebuild.
To keep it, create a code signing certificate in Keychain Access
(Certificate Assistant → Create a Certificate, type "Code Signing") and build with:

```bash
SIGN_IDENTITY="Your Certificate Name" scripts/build-app.sh
```

## Keyboard shortcuts

| Key | Action |
|---|---|
| Enter | Open |
| F2 | Rename |
| Cmd+X / Cmd+C / Cmd+V | Cut, copy, paste |
| Cmd+Delete, Forward Delete | Move to Trash |
| Shift+Cmd+Delete | Delete permanently (asks first) |
| Cmd+Z | Undo move, rename or Trash |
| Shift+Cmd+N | New folder |
| Cmd+T | New tab |
| Cmd+W | Close tab, or the pane if it is the last tab |
| Cmd+1 to Cmd+4 | Switch pane |
| Tab / Shift+Tab | Next / previous pane |
| Shift+Cmd+D | Split side by side |
| Ctrl+Tab / Ctrl+Shift+Tab | Next / previous tab |
| Backspace, Cmd+[ | Back |
| Cmd+] | Forward |
| Cmd+Up | Up one folder |
| Cmd+L | Edit the address |
| F5, Cmd+R | Refresh |
| Shift+Cmd+. | Show hidden files |
| Option+Cmd+S | Show or hide the sidebar |
| Ctrl + / Ctrl − (or Cmd) | Zoom the current tab in or out |
| Ctrl+0 | Normal size |
| Ctrl+Shift+1 to 6 | Extra large, large, medium, small icons, list, details |

F2 and F5 need the Fn key on most Mac keyboards. While you are typing in a field, the keys
above edit the text as usual.

## File safety

- Nothing is overwritten without asking: Replace, Skip or Keep Both. Replaced items go to the Trash.
- Cut only marks files. They move when Paste succeeds.
- Copies are written under a temporary name and put in place only when complete.
- Between drives, the original is deleted only after the copy has been checked.
- A folder cannot be moved or copied into itself.
- Undo never overwrites anything.

## Panes and drag and drop

- Choose a layout in the toolbar or the View menu: single, side by side, stacked or 2x2.
- "Copy to Other Pane" and "Move to Other Pane" (right-click or File menu) use the pane you used last.
- Dragging moves within a drive and copies between drives. Hold Option to copy.

## Sidebar

- Click a favourite or drive to open it in the active pane.
- Add a folder: right-click it → Add to Favourites. Remove or eject from the sidebar's right-click menu.

## Saved state

The layout, divider positions, tabs, sorting and hidden-file setting are restored at the next launch.
They are stored with your favourites in `~/Library/Application Support/TH Explorer`.
If a saved folder no longer exists, its nearest parent opens instead.

## Project layout

| Folder | Contents |
|---|---|
| `Sources/ExplorerCore` | File operations, browsing and saved state. No UI. |
| `Sources/THExplorer` | The AppKit app. |
| `Tests/ExplorerCoreTests` | Tests for ExplorerCore. |

## Not in version 1

Search with filters, zip/unzip, preview pane.
