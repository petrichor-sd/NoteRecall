# NoteRecall

[简体中文](README.zh-CN.md) · macOS 14+ · Swift & AppKit · [MIT](LICENSE)

Revisit a note you forgot you wrote. NoteRecall places one Markdown excerpt on your Mac desktop, underneath your regular windows. Every 30 minutes it draws another note. Click **Open ↗** to pick up where you left off in Obsidian.

[**Download for Mac · Universal DMG**](https://github.com/petrichor-sd/NoteRecall/releases/download/v0.1.0/NoteRecall-0.1.0-macOS-universal.dmg) · [SHA-256](https://github.com/petrichor-sd/NoteRecall/releases/download/v0.1.0/SHA256SUMS.txt) · [Screenshot](docs/NoteRecall.png)

![NoteRecall switches between two sample notes and resizes the desktop card](docs/NoteRecall-demo.gif)

## Install on a Mac

1. Download the DMG above for **Apple silicon or Intel** running macOS 14 or later. No compiler required.
2. Open the disk image, drag **NoteRecall** to **Applications**, then eject the disk image.
3. Launch NoteRecall from Applications. Choose folders containing Markdown notes you are comfortable showing on your desktop. Right-click the card to change folders or quit.

**First launch.** This build is ad-hoc signed, with no Developer ID signature or Apple notarization. macOS may block it. If you trust the source, consult [Apple’s guidance](https://support.apple.com/en-us/102445). You can also build from source below.

## Build from source and try two sample notes

You need a Mac with Xcode Command Line Tools. If `xcrun --find swiftc` fails, run `xcode-select --install` and finish the installation first.

```sh
git clone https://github.com/petrichor-sd/NoteRecall.git
cd NoteRecall
make run
```

1. Choose the [Examples](Examples) folder in the first-launch dialog. Cancel to quit without selecting a folder.
2. Show your desktop. Click the circular arrow to switch between the mint plant and the walk home.
3. Right-click the card and select **Choose folders…** to replace the sample folder with one or more folders from an existing Obsidian vault. Hold Command to select several at once.

Previewing works without Obsidian. **Open ↗** needs Obsidian and a note inside a vault it recognizes. The example folder on its own is not a registered vault.

## Make it yours

| Action | Control |
| --- | --- |
| Move the card | Drag the card body |
| Resize it | Drag the lower-right corner or right-click for three presets |
| Draw again | Click the circular arrow |
| Change sources or quit | Right-click the card |

NoteRecall is a standalone desktop app with no Dock icon. For a local build, quit the app and copy `.build/NoteRecall.app` to your Applications folder. Launch it from there. Nothing adds itself to Login Items.

## What gets displayed

- Each draw scans the selected folders and subfolders for `.md` files, skipping hidden entries and symbolic links. The deck resets on relaunch or a folder change. A new round avoids repeating the last note when another readable note is available.
- The card reads up to 128 KiB per note as UTF-8. It prefers a simple front matter title and summary, then falls back to a heading or filename and a body excerpt. It handles common Markdown, not every YAML or Markdown construct.
- The card uses the full file path for Obsidian links. If a note moves, draw again. If nothing is readable, check local downloads and permissions. The app retries after a minute.

**Privacy.** Anyone who can see your desktop can see the excerpt, including during screen sharing. Choose folders accordingly. NoteRecall reads notes without editing them. It stores folder paths, card size and position in local preferences. It has no analytics or network client. Your file provider may download cloud files. Opening a note passes its path to the registered Obsidian URL handler.

## Development

`make test` runs checks on temporary files. `make build` compiles and locally signs the app for the current Mac. No third-party packages are required.

[Inbox.swift](Sources/Inbox.swift) handles scanning, drawing and excerpts. [main.swift](Sources/main.swift) manages the window, folder picker and timer. To report a problem, include your macOS version and a minimal fictional note that reproduces it. Please keep private notes and paths out of issues.
