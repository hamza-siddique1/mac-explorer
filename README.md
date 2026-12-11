# TH Explorer

A native macOS file manager with a Windows Explorer feel. Requires macOS 14 or later.

## Build and run

You need Xcode or the Command Line Tools (`xcode-select --install`). No other dependencies.

```bash
scripts/run.sh        # build and launch
```

```bash
scripts/build-app.sh  # only build "build/TH Explorer.app"
```

```bash
scripts/test.sh       # run the tests (they only touch temporary folders)
```

## Full Disk Access

macOS protects some folders (Mail, Safari data, other apps' data). To browse them, open
System Settings → Privacy & Security → Full Disk Access, add `build/TH Explorer.app`, and reopen it.

The build is signed ad hoc by default, so macOS may forget this permission after a rebuild.
To keep it, create a code signing certificate in Keychain Access
(Certificate Assistant → Create a Certificate, type "Code Signing") and build with:

```bash
SIGN_IDENTITY="Your Certificate Name" scripts/build-app.sh
```

## Progress

- [x] a. Single pane browsing and navigation
- [ ] b. File actions, safety rules and tests
- [ ] c. Tabs and shortcuts
- [ ] d. Multiple panes and drag and drop
- [ ] e. Sidebar, state restore and polish

## Keys available now

| Key | Action |
|---|---|
| Enter | Open |
| Backspace, Cmd+[ | Back |
| Cmd+] | Forward |
| Cmd+Up | Up one folder |
| Cmd+L | Edit the address |
| F5, Cmd+R | Refresh |
| Shift+Cmd+. | Show hidden files |
