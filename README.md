# Bilderwald

Calm, ad-free iPhone and iPad app (German and English) for children aged 3–6 about native animals. This is the
**MVP**: habitat *Wald* with eight real animal photos, two games (puzzle and pairs), a narrator voice, a daily
play-time limit for parents, free, no purchases. (The concept document is kept locally and is not part of the
repository.)

## Tech

- Swift 6, SwiftUI, iOS 17+, iPhone (landscape) and iPad (any orientation, layouts adapt)
- No third-party code, no network access, no analytics. All content ships inside the app.
- `Bilderwald/` is a synchronized folder: new files are picked up by Xcode automatically.

```
Bilderwald/
  App/           entry point, top-level navigation, bedtime screen
  Model/         content loading (animals.json), photo cropping, game progress, daily play-time limit
  Views/         Home, Puzzle, Memory, Parents (parental gate, settings, credits), Shared (theme, forest scene)
  Content/       animals.json, parent-info.json, Photos/*.jpg  ← everything editable without code
  Assets.xcassets         app icon, word mark, owl (source: Resources/App-Graphics/owl-on-branch.svg)
  Localizable.xcstrings   UI texts (source language German)
scripts/
  fetch_photo.py download a Commons photo and record its credits
  run.sh         build and launch in a simulator
  store_screenshots.sh   App Store screenshots (iPhone 6.9", iPad 13", German and English)
  asc.py         App Store Connect API: texts, age rating, price, screenshots
AppStore/        store texts (texts.de.md, texts.en.md); screenshots are generated, not committed
docs/PRIVACY.md  privacy policy (linked from the App Store)
```

## Adding or replacing photos

All animals live in `Bilderwald/Content/animals.json`. The app shows every entry whose photo exists; no code change
is needed. The credits page in the parents' area is generated from the same file.

```sh
# Replace a photo (license is checked, attribution is filled in automatically)
python3 scripts/fetch_photo.py badger "https://commons.wikimedia.org/wiki/File:…"

# New animal
python3 scripts/fetch_photo.py red-fox "https://commons.wikimedia.org/wiki/File:…" \
    --name "Fuchs" --scientific "Vulpes vulpes" --sentence "Das ist der Fuchs. Er hat einen buschigen Schwanz."

# Adjust the crop: centre (0…1) and zoom (1 = whole photo)
python3 scripts/fetch_photo.py red-deer --focus 0.42 0.7 --zoom 2
```

Then check the `author` field (copied verbatim from the file page, sometimes with extra words) and look at the
crops in the simulator (`scripts/run.sh "iPhone 18 Pro" -demoScreen picker`).

Only CC0, public domain, CC BY and CC BY-SA are accepted; NC and ND licenses are rejected by the script.
Own photos of the organization: copy the file to `Content/Photos/<id>.jpg` and write the `photo` block by hand
(license e.g. `"alle Rechte vorbehalten"`, `licenseUrl` and `source` may be empty strings).

### Fields of `animals.json`

| Field | Meaning |
| --- | --- |
| `id` | lowercase English, hyphenated; also the photo file name |
| `name`, `sentence` | per language: `{"de": "…", "en": "…"}`; German is the fallback |
| `moreInfo` | longer text per language; it is the script of the long recording (not shown on screen) |
| `photo.focusX/Y` | crop centre, 0…1 from left/top |
| `photo.zoom` | crop magnification for animals that are small in the photo |
| `photo.title/author/license/licenseUrl/source/changes` | attribution as required by the license |

## Narrator recordings

`Bilderwald/Content/Audio/<id>.<clip>.<language>.m4a`, e.g. `lynx.short.de.m4a`. Clips:

| Clip | Text | Played |
| --- | --- | --- |
| `name` | the animal's name | when a pair is found, and when a photo on the pairs completion card is tapped |
| `short` | `sentence` | when a puzzle is finished |
| `long` | `moreInfo` | when the photo on the puzzle completion card is tapped (speaker badge) |

Besides the animal clips there is `bedtime.<language>.m4a`, spoken when the daily play time is over.
A missing recording is simply skipped; missing languages fall back like the texts. Parents can switch the narrator off.

Current recordings: AI voice "Tilly Bramble" (ElevenLabs `eleven_v4` via Magnific), stability 0.8, the text
prefixed with `[calm, natural, warm voice] `, no exclamation marks or ellipses in the opening. Same voice for
German and English. To replace one: generate an mp3 with the same settings and convert it:

```sh
afconvert -f m4af -d aac -b 64000 -c 1 in.mp3 Bilderwald/Content/Audio/lynx.short.de.m4a
```

If the text changes, update `sentence`/`moreInfo` in `animals.json` too, so screen and voice match. The AI notice
in the parents' area ("Bild- und Tonnachweise") must name the voice and tool that were used.

## Languages

German (source) and English. The app follows the device language unless parents pick one under "Sprache" in the
parents' area (stored as `appLanguage`; applies at once to texts, recordings and the parental gate). Other languages
fall back to English or German according to the user's language list.

- UI texts: `Bilderwald/Localizable.xcstrings`.
- Content: every text in `animals.json` and `parent-info.json` has one entry per language (`"de"`, `"en"`).
- To add a language: add it to the string catalog in Xcode and translate, then add the same language key to the
  content JSON files. `scripts/fetch_photo.py <id> --lang <code> --name … --sentence …` fills in animal texts.
- After adding UI strings outside Xcode, build once in Xcode so the catalog picks them up.

## Release

Before each release:

- Check `Content/parent-info.json` (about, imprint, privacy, tips; parents are addressed with "du") and keep
  `docs/PRIVACY.md` in step with it.
- Check that no network code, SDK or analytics was added (`grep -rn "URLSession\|WKWebView\|import Network" Bilderwald`).
- Raise `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in the project settings.
- Check the Magnific/ElevenLabs terms for using generated voices in a published app.

App Store Connect, first release:

1. Register the bundle id with `python3 scripts/asc.py bundleid` (done for 1.0), then create the app by hand
   (the API cannot): bundle id `de.pluralog.Bilderwald`, name "Bilderwald",
   primary language German, SKU e.g. `bilderwald`.
2. App Privacy: "Data Not Collected" (by hand; the API does not cover it).
3. Texts and settings via the API (key and review contact live in `~/.appstoreconnect`, never in this repo):
   ```sh
   python3 scripts/asc.py check        # read-only overview
   python3 scripts/asc.py metadata     # name, subtitle, description, keywords, URLs (de-DE, en-US)
   python3 scripts/asc.py appinfo      # Education, Kids "5 and under", age rating, rights, review notes, build
   python3 scripts/asc.py pricing      # free, all countries
   scripts/store_screenshots.sh && python3 scripts/asc.py screenshots
   ```
4. Upload a build (raise `CURRENT_PROJECT_VERSION` first; every upload needs a new build number), either in Xcode
   (Product → Archive → Distribute App) or on the command line. The upload uses the Apple ID signed in to Xcode;
   the team API key has no access to cloud-managed distribution certificates.
   ```sh
   xcodebuild -project Bilderwald.xcodeproj -scheme Bilderwald -destination 'generic/platform=iOS' \
     -configuration Release -archivePath build/Bilderwald.xcarchive -allowProvisioningUpdates archive
   xcodebuild -exportArchive -archivePath build/Bilderwald.xcarchive -exportOptionsPlist ExportOptions.plist \
     -exportPath build/export -allowProvisioningUpdates      # uploads directly (destination = upload)
   ```
   When it has been processed,
   run `asc.py appinfo` again (attaches the build) and `asc.py testinfo` for TestFlight.
5. Check everything in App Store Connect and submit for review by hand.

## Debug launch arguments

`-demoScreen picker|puzzle|memory|parents|bedtime`, `-demoAnimal <id>`, `-demoSolve YES` (solves the game at once),
`-demoUnlocked YES` (skips the parental gate), `-demoProgress 0.5` (part of a game already solved, for screenshots), `-puzzleLevel 0…3`, `-memoryLevel 0…3`. Example:

```sh
scripts/run.sh "iPad Pro 13-inch (M5)" -demoScreen puzzle -demoAnimal tawny-owl
```

## License

The source code is under the MIT license (`LICENSE`). Not covered by it:

- **Animal photos** (`Bilderwald/Content/Photos/`): each under its own Creative Commons license; author, license
  and source are listed in `animals.json` and in the app's credits page.
- **Narrator recordings** (`Bilderwald/Content/Audio/`): generated with an AI voice (ElevenLabs via Magnific);
  all rights reserved.
- **App icon, word mark and graphics** (`Assets.xcassets`, `Resources/`): all rights reserved.
