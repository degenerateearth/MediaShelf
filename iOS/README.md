# MediaShelf for iPhone

This separate iOS 17+ target leaves the Intel app and portable database alone. It uses the same four video extensions and a standalone copy of the Mac filename parser and requisite model declarations from f71d6e0. No service, account, database migration or network artwork lookup is required.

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
