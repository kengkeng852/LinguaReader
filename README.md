<img src="Native/Resources/Assets.xcassets/AppIcon.appiconset/Icon.png" width="88" alt="LinguaReader icon">

# LinguaReader

Read English books with Thai help when you need it. LinguaReader pairs a native iPhone reader with a standalone browser edition. Both include *The Lighthouse Keeper*, a short story you can try without an account or API key.

## Read on iPhone

1. On a Mac with Xcode and an iOS simulator installed, open [Native/LinguaLeaf.xcodeproj](Native/LinguaLeaf.xcodeproj).
2. Select the **LinguaLeaf** scheme and an iPhone simulator running iOS 17 or later. Press **⌘R**.
3. Open the sample in **Library** or tap **+** to import a DRM-free, reflowable EPUB.

Swipe or tap the page edges to turn pages. Tap the center to show controls. Tap an underlined expression for a hint, or long-press and drag to select your own phrase. Save useful expressions to **Word bank** and review them later.

English-to-Thai translation uses Apple Translation on supported iOS 18+ devices. Download both languages before reading offline. Prepared notes work without translation downloads.

### Add your own study notes

Select two matching files in the iPhone file picker, together or one at a time.

| File | Purpose |
| --- | --- |
| `My Book.epub` | Original English text |
| `My Book.study.json` | Thai vocabulary and grammar notes for that edition |

The reader matches notes to paragraphs so they stay with the text when you change font size. A companion replaces the built-in tutor for that book, including passages without notes. With an EPUB alone, the built-in tutor provides hints.

See the [iPhone setup guide and companion JSON example](Native/iPhone%20setup.md#study-companions) for the file format. The project and scheme retain the original LinguaLeaf name.

## Try the browser edition

From the repository root, run the following with Python 3.

```sh
python3 -m http.server 48731 --bind 127.0.0.1 --directory web
```

Open [the local reader](http://127.0.0.1:48731/). On macOS you can also double-click `Open LinguaReader.command`. The web reader accepts EPUBs and standalone LinguaReader JSON books. Use the iPhone app for separate study companions.

## Storage and privacy

Each installation keeps its own library, progress, bookmarks and vocabulary. There is no automatic sync between the browser and iPhone. Keep backups of your originals before clearing browser data or removing the app.

The repository includes a sample and a built-in glossary. Keep personal books, companion files and signing credentials outside version control. Serve only the `web` directory on localhost, since any files placed there can be served.

## Development

- **iOS** — Run `bash Native/check-ios.sh` on macOS to compile for the simulator without signing. See [device setup](Native/iPhone%20setup.md) for installation.
- **Web** — With the local server running, install Node.js and Google Chrome, then run `npm ci` and `npm test` in a second terminal.
- **Dependencies** — The native reader vendors [ZIPFoundation](Native/Vendor/LICENSE). The web edition includes [fflate](web/fflate.LICENSE), Lucide icons and local fonts with [license files](web/licenses).
