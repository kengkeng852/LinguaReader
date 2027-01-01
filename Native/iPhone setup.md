# LinguaReader on iPhone

This is a native SwiftUI project for iOS 17 and later. It uses local storage, system speech, a bundled English–Thai glossary and ZIPFoundation 0.9.21. No server, API key or JavaScript runtime is required.

## Try it on the Mac first

On Apple Silicon, run `bash Native/compile.sh` from the repository root and open `Native/Build/LinguaReader.app`. It uses the shared SwiftUI views with Mac controls. The website, Mac preview and iOS app each keep their own progress, saved words and imported books.

## Install your personal development build

1. Check available Mac storage. Install full [Xcode](https://developer.apple.com/xcode/) with iOS platform support. Choose a version that supports the iOS version on your phone. The standalone command line tools cannot build an iPhone app.
2. Open [LinguaLeaf.xcodeproj](LinguaLeaf.xcodeproj) in Xcode. In Xcode Settings → Accounts, sign in directly with your Apple Account. Keep credentials out of the project.
3. Select the blue LinguaReader project and the LinguaLeaf target. In Signing & Capabilities, enable automatic signing and pick your team. If the bundle identifier is unavailable, change it to your own unique identifier.
4. Connect and unlock your iPhone, trust the Mac if prompted and select the iPhone as the run destination. Follow Xcode’s pairing prompts. If requested, turn on [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/) in iPhone Settings → Privacy & Security, restart the phone and confirm.
5. Press ⌘R. After launch, open the sample book. Xcode may require periodic re-signing. Keep the same bundle identifier and avoid deleting the app when updating to preserve local data.

The public checkout includes the sample story. Import your own books from Files.

## First reading session

- Open the sample story in Library. Use + to import a standalone text EPUB or a LinguaReader JSON file from Files. A raw EPUB can include extra front matter. It receives local rule-based assistance, not a full translation.
- Tap an underlined phrase to study it, or Study to browse the current section. Tap the speaker for English pronunciation. Use the bookmark in the word sheet to save the phrase.
- Tap a grammar note for a Thai explanation. Long-press a word and drag to select a phrase for lookup.
- Swipe horizontally or tap the edges to turn pages. Tap the center to hide or show controls. Use Aa for size, paper colour, hints and fonts. Parallel Thai text is available only for books with translated paragraphs.
- Tap the book title for contents, bookmarks or search. Return to Library to see Word bank and Review. Marking a meaning as known suppresses its hint; Study again restores it.
- Imported content stays on this device. There is no automatic transfer from Google Drive, the Mac or the browser. Keep your original files backed up.

## Verification

The additional flow and edition comparison tests require local book fixtures that are omitted from the repository.

With full Xcode, run ./check-ios.sh to compile the simulator target without signing. Then test on iPhone. Verify text selection, hints, chapter navigation, swipes and edge taps, font scaling, file imports, audio, offline launch and position restore after quitting. A physical iPhone still needs personal signing and on-device testing.

## Study companions

In Library, tap **+** and select both `Book.epub` and `Book.study.json` in Files. You can also import the EPUB first and add the study file later. Multiple pairs can be selected at once. Check for **Study notes attached** on the book row and tap **Study** while reading. The app keeps a local copy of the extracted text with notes. The input files stay unchanged.

Importing a revised companion replaces all previous companion notes for that book. Include any old notes you want to keep. Reading progress, bookmarks and saved words stay in the journal. When a study companion is attached, only its vocabulary and grammar appear, even on pages with no notes. EPUBs without a companion use the built-in tutor. A standalone book JSON must use a name ending in plain `.json`, outside the reserved `.study.json` suffix.

For an EPUB imported before companion support, select the original EPUB again with its notes to recover its filename. Identical imported text reuses the library entry. A bundled edition is separate from your imported copy.

### Study JSON version 1

This example assumes the first extracted paragraph reads “We agreed to wait.” Paragraph positions start at 1 across the whole EPUB, including front matter and headings. Combine all notes for a paragraph in a single entry. Use exact English substrings including capitalization. The app calculates the on-screen grammar row from the paragraph number, so use 0 for the legacy `i` field.

```json
{
  "version": 1,
  "notes": [{
    "paragraph": 1,
    "words": [["agreed", "ตกลง"]],
    "grammar": [{
      "i": 0,
      "title": "agree to + verb",
      "hint": "agree to do something",
      "note": "ตกลงที่จะทำอะไรบางอย่าง",
      "en": "We agreed to wait.",
      "term": "agreed to wait"
    }]
  }]
}
```

The optional top-level `textSHA256` is the lowercase SHA-256 of the UTF-8 extracted English paragraphs joined with one LF and no trailing LF. Include it to verify editions. Without a fingerprint, filenames must match apart from case and the extension. Mismatched words, grammar sentences, duplicate paragraph entries and ambiguous matches are rejected.

From Native, convert an existing full LinguaReader study book to a companion using the same EPUB parser as the app.

```sh
swiftc -whole-module-optimization Vendor/Sources/ZIPFoundation/*.swift Sources/Book.swift Tests/MakeStudy.swift -o Build/make-study
Build/make-study /path/Book.epub /path/prepared.json /path/Book.study.json
Tests/companions.sh /path/Book.epub /path/Book.study.json
```

The converter expects the prepared English paragraphs in EPUB order. It exports vocabulary and grammar only. The integration test expects a multi-page book with both types of notes.
