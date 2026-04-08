# YouTube Minus

An offline YouTube video library for iOS. Paste a YouTube URL, download the video, watch it anytime — no internet required.

Sideload via **Feather** or **TrollStore**. Not available on the App Store.

---

## Features

- Download any YouTube video or playlist for offline playback
- Downloads continue with the **screen locked**
- Automatic subtitle download and sync
- Library organized by channel with thumbnails and metadata
- Built-in player with subtitle overlay, picture-in-picture, and AirPlay
- Progress tracking — resume where you left off
- All processing happens **on-device** — no server, no account, no backend

---

## How It Works

The core challenge is extracting YouTube streaming URLs on iOS without a remote server. This project solves it by embedding a full **CPython 3.13** interpreter directly in the app bundle and running **yt-dlp** as a Python library.

### Embedded Python + yt-dlp

- Uses [BeeWare's Python-Apple-Support](https://github.com/beeware/Python-Apple-support) (`Python.xcframework`) to embed CPython 3.13
- yt-dlp runs via `PyRun_SimpleString` with proper GIL management across GCD threads
- Python C extensions (`lib-dynload`) are repackaged as `.dylib` files inside `Frameworks/PythonDynload/` — this causes Feather and other sideloaders to re-sign them with a valid developer certificate, satisfying iOS's `dlopen` code-signing requirement

### Downloads

- Uses HTTP `Range` requests in 10 MB chunks to avoid YouTube's connection throttling and dropped connections
- Separate video and audio streams are muxed into a single `.mp4` using `AVAssetExportSession`
- Background downloads (screen locked) use a silent `AVAudioSession` loop under iOS's `audio` background mode

---

## Building

### Requirements

- Xcode 15+
- iOS 16+ device
- [Feather](https://github.com/khcrysalis/Feather) or [TrollStore](https://github.com/opa334/TrollStore) for installation

### Steps

1. Clone the repo
2. Open `YouTubeMinus.xcodeproj` in Xcode
3. Build for a real device (`⌘B`) — the build phase automatically copies and packages the Python C extensions into `Frameworks/PythonDynload/`

To produce an IPA for Feather:

```bash
xcodebuild \
  -project YouTubeMinus.xcodeproj \
  -scheme YouTubeMinus \
  -sdk iphoneos \
  -configuration Release \
  -arch arm64 \
  CODE_SIGN_IDENTITY=- \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGNING_ALLOWED=NO

mkdir -p Payload
cp -r build/Build/Products/Release-iphoneos/YouTubeMinus.app Payload/
zip -r YouTubeMinus.ipa Payload
rm -rf Payload
```

Sideload `YouTubeMinus.ipa` with Feather or TrollStore.

---

## Stack

| Component | Purpose |
|---|---|
| Swift / SwiftUI | UI and app logic |
| CPython 3.13 (BeeWare) | Embedded Python interpreter |
| yt-dlp | YouTube extraction — runs as an embedded Python library |
| AVFoundation | Video playback and stream muxing |
| GRDB | Local SQLite database |
| Kingfisher | Thumbnail image caching |
| Factory | Dependency injection |

---

## Project Structure

```
YouTubeMinus/
├── App/                        # Entry point, AppDelegate, DI container
├── Core/
│   ├── Downloader/             # PythonBridge, yt-dlp service, download queue
│   ├── Player/                 # AVPlayer wrapper, subtitle rendering
│   ├── Library/                # Creator/playlist management
│   └── Database/               # GRDB models and migrations
├── UI/                         # SwiftUI views (library, player, downloads, settings)
└── Resources/
    └── python/
        ├── lib/python3.13/     # Python standard library
        └── packages/           # yt-dlp + certifi
Python.xcframework/             # BeeWare CPython 3.13 for iOS (device + simulator)
```

---

## File Storage

Downloaded videos are stored in the app's Documents directory, accessible via the Files app:

```
Documents/Library/{channel_id}/{video_id}/{video_id}.mp4
```

---

## Notes

- YouTube CDN tokens in extracted URLs are short-lived. Downloads must be started while online — playback is fully offline after that.
- If a download fails, tap the item in the Downloads tab to see the full error log.
- This project uses YouTube's internal APIs via yt-dlp. Use responsibly and for personal use only.

---

## License

MIT
