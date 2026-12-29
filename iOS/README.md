# MediaShelf for iPhone

This separate iOS 17+ target leaves the Intel app and portable database alone. It uses the same four video extensions and a standalone copy of the Mac filename parser and requisite model declarations from f71d6e0. Browsing and playback work offline. Optional cover searches use public APIs with no account or key.

## Try on an iPhone 16e

1. Open MediaShelf.xcodeproj in a current Xcode on a Mac. Select the MediaShelf target, a personal signing team and a unique bundle identifier if needed. Select your paired iPhone, enable Developer Mode if prompted, and run. Disconnect the Mac cable once installed.
2. Use a spare USB-C drive visible in Files → Browse → Locations. Apple specifies one data partition and supports APFS (including encrypted), HFS+, exFAT, FAT32 and FAT. exFAT is practical for large files. Back up before any formatting. Try a powered USB hub if power is insufficient. The 16e port runs at USB 2 speeds up to 480 Mb/s, with actual throughput lower.
3. To generate harmless silent test media with FFmpeg, run `sh Tests/fixtures.sh` from iOS and copy the printed folder onto the drive. Choose that folder using Add Folder. The app scans recursively, skips hidden files, packages, links and MediaShelf Data, and reads videos in place. Choose local folders only. Files also offers third-party locations that may use their own network access.
4. Check Movies, TV Shows, Search and the Estuary poster. Use names like Movies/Sundrift (2024).mp4 and TV/Estuary/Season 1/Estuary S01E02 - Storm.mp4. Episode numbering or a season token in the filename matters. Equal parsed series titles group together. Next episode selects the following detail view, including across seasons. Press Play to start it.
5. Test MP4, M4V and MOV with device-compatible codecs. Verify seeking, pause, Done, progress bars, relaunch and resume. Finish a clip to clear progress. MKV is listed with an explanation. Invalid.mov should fail gracefully. A container alone cannot guarantee AVPlayer compatibility. There is no transcoding or DRM support.
6. Relaunch with the drive attached and detached. Test denial, cancellation, removal during playback, Refresh, and choosing the folder again. A buffered clip may continue until AVPlayer reports failure. Use Done then Refresh if playback stalls. Verify drive contents and modification dates are unchanged. Disconnect clears the saved folder bookmark. Playback history keyed by root and relative paths stays in app preferences. Moving a folder may reset resume. Removing the app removes its local data.

Artwork is read locally from matching video basenames (.jpg, .png, .jpeg), then poster.jpg, poster.jpeg, poster.png, folder.jpg or cover.jpg beside the video or one folder up for shows within the selection, then embedded common metadata. Thumbnails use a bounded memory cache. Reconnect to reload changed artwork. Original procedural art fills gaps.

## Checks

Run from iOS on a Mac.

```sh
xcodebuild -project MediaShelf.xcodeproj -scheme MediaShelf -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcrun swiftc -D SCAN_TEST Sources/{Film,Parser,Scanner}.swift Tests/main.swift -o /tmp/shelf-test
/tmp/shelf-test
```

The Codex Cloud SwiftUI viewer compiles Sources to WebAssembly. It starts on seven fictional entries. The folder controls swap sample state, and Play and Pause each advance ten simulated seconds. Reload resets progress. No actual USB, persistence, cover extraction, device codec or iOS permission checks run there. To repeat the viewer test with Python Playwright and Chromium installed on the Cloud machine, run `python Tests/preview.py 3000` while the viewer is serving that port.

Apple references include [iPhone 16e specifications](https://support.apple.com/en-us/122208), [external storage](https://support.apple.com/en-euro/guide/iphone/iph95baac91f/ios) and [directory access](https://developer.apple.com/documentation/uikit/providing-access-to-directories).

## Optional artwork

Open a title → Find cover art. Choose image from Files works without a search and accepts a readable image up to 20 MB. Use a local file to stay offline. Otherwise review and edit the full search text. Add a year if helpful. Nothing is submitted as you type. Avoid private names. Search sends that field in a GET request to the named provider plus fixed API parameters, app identification and ordinary network information such as IP address. The series or movie determines the provider. The app does not attach a path, file, library listing, playback history or account. Like any search service, providers can log queries. Neither API requires a credential so there is no Keychain entry.

Select a result to fetch its image from the provider CDN. Check the source link, then tap Use this cover. One override applies across all episodes grouped under a series title in the selected library. Restore local art removes the override. Search results are transient. A chosen thumbnail and matching source details are cached only in the app’s protected, purgeable Caches directory, keyed by a digest of the folder and series or relative movie path. Disconnect does not delete overrides. iOS can evict them. Local sidecars and embedded artwork remain unchanged. No background requests, tracking, uploads, automatic retry or redirects. Rate limits, no eligible matches and offline failures leave previous covers available.

- [TVmaze public API](https://www.tvmaze.com/api) for series. Search by name, then compare premiere year and language. API data is attributed with source links under [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). Retain credit and share adapted data under that license if redistributed. Poster rights remain with their owners. TVmaze permits client image caching. This implementation keeps only a selected, downsampled image for personal display.
- [Wikimedia Commons](https://commons.wikimedia.org/) for movie posters via [MediaWiki imageinfo](https://www.mediawiki.org/wiki/API:Imageinfo). Only Public domain or CC0 labels qualify. Licensing metadata may be wrong or incomplete. Verify the file page and local rights. Many modern movies have no eligible poster. The app identifies itself per [Wikimedia API policy](https://foundation.wikimedia.org/wiki/Policy:Wikimedia_Foundation_API_Usage_Guidelines). No TMDB integration or account is required.
- Cloud demo uses generated fictional choices and changes the poster palette without network requests. It does not exercise native APIs, Files import or persistence. Run the existing preview test for both mock searches and restore. On a Mac, test the response decoders offline with the following commands.

```sh
xcrun swiftc -D COVER_TEST Sources/CoverService.swift Tests/Covers.swift -o /tmp/shelf-covers
/tmp/shelf-covers
```

On iPhone first test with airplane mode and a local JPEG, relaunch and restore. Check that failed searches keep the local cover. Only if comfortable sending a public query, try one series and one classic film. Verify attribution, matching, cancellation and the saved cover after relaunching offline.
