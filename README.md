<p align="center"><b>English</b> · <a href="README.ko.md">한국어</a> · <a href="README.ja.md">日本語</a></p>

<p align="center"><img src="docs/readme-assets/app-icon.png" width="112" alt="Mellow"></p>

<h1 align="center">Mellow</h1>

<p align="center"><b><i>Little moments, lasting memories.</i></b></p>

<p align="center"><img src="docs/readme-assets/hero.jpg" width="100%" alt="Three stills from one Mellow vlog: a coastal road, a street seen from a tram, and a railway signal under a blue sky"></p>

Mellow is an iPhone app for making short vlogs out of everyday moments.

Record a few seconds at a time, put the clips together, add a caption and a little music, and keep the day as one finished video.

<p align="center"><a href="https://apps.apple.com/app/id6851109478"><img src="docs/readme-assets/app-store-badge-en.svg" height="48" alt="Download on the App Store"></a></p>

<p align="center"><sub>Version 1.0 · Released December 25, 2026 · iPhone, iOS 18.0 or later</sub></p>

## A day, in small pieces

You don't need an extraordinary day to create a beautiful memory.

Mellow is deliberately small.
It opens to the camera, records clips of up to about five seconds, and keeps editing to the few things a short vlog needs.
It is not a professional video editor, and it does not try to be one.

<!-- Reserved: screenshots/en/06-export.png replaces trim.png once a final export-result capture is available. -->
<table>
  <tr>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/en/01-capture.png" width="240" alt="Capture"><br>
      <b>Capture</b><br>
      <sub>Tap once and keep a moment.</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/en/02-edit.png" width="240" alt="Edit"><br>
      <b>Edit</b><br>
      <sub>Arrange your clips in one place.</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/en/trim.png" width="240" alt="Trim"><br>
      <b>Trim</b><br>
      <sub>Keep only the part you love.</sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/en/03-caption.png" width="240" alt="Caption"><br>
      <b>Caption</b><br>
      <sub>Add a place, a time, or a thought.</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/en/04-music.png" width="240" alt="Sound"><br>
      <b>Sound</b><br>
      <sub>Balance music with the original sound.</sub>
    </td>
    <td align="center" width="33%" valign="top">
      <img src="docs/readme-assets/screenshots/en/05-preview.png" width="240" alt="Review and save"><br>
      <b>Review and save</b><br>
      <sub>Watch it through, then save or share.</sub>
    </td>
  </tr>
</table>

## What you can do

- **Capture**: Record with the rear or front camera using 1, 2, 3, 4, or 5 second presets, or stop early.
- **Import**: Bring in vertical QuickTime videos (H.264 or HEVC) from Photos, and choose a 1–5 second part of a longer one.
- **Edit**: Trim, reframe, reorder, and delete clips, with undo and redo.
- **Caption**: Choose from five font styles and adjust size, color, outline, opacity, and position.
- **Sound**: Set the original sound per clip and add one of ten built-in music tracks with automatic fades.
- **Save and share**: Save the finished video to Photos or send it with the iOS Share Sheet.

Mellow 1.0 makes vertical 9:16 videos and keeps one project at a time, the most recent one.

## Private by design

There is no account, no advertising, and no analytics.
Recording, editing, and exporting all happen on your iPhone, and Mellow never changes or deletes your original videos in Photos.
Mellow never uploads your videos; you decide when to share them.

## Requirements

| | |
|---|---|
| **Device** | iPhone |
| **System** | iOS 18.0 or later |
| **Quality baseline** | Validated against iPhone 12 |
| **Languages** | English, Korean, Japanese (follows your iOS settings) |
| **Current version** | 1.0 (build 2) |

## Video export

| | |
|---|---|
| **Resolution** | 1080 × 1920 (9:16) |
| **Frame rate** | 30 fps |
| **Video** | H.264 High Profile, SDR (BT.709), 12 Mbps target average |
| **Audio** | AAC-LC, 48 kHz stereo, 192 kbps |
| **File** | MP4 |

## Built with

Mellow is written in Swift with Apple frameworks only and has no third-party SDKs or packages.

| | |
|---|---|
| **Interface** | SwiftUI, Observation, UIKit |
| **Camera and media** | AVFoundation, Core Media, Core Image, Media Toolbox, Accelerate |
| **Text and motion** | Core Text, Core Motion |
| **Storage and library** | SwiftData, PhotosUI, Photos |

## Building from source

Open `Mellow.xcodeproj` in Xcode and run the `Mellow` scheme.

The ten music tracks used in the App Store version are **not included** in this repository.
Because of that, a fresh clone behaves differently from the released app:

- **Debug** builds show a warning, and the music tracks appear as unavailable.
- **Release** builds stop with an error, because the build verifies the exact music files.

The camera needs a physical iPhone.
Project documents are in [`docs/`](docs/) and are mostly written in Korean.

## Support

[Get support](https://lunalism.github.io/Mellow/support/) · [Privacy policy](https://lunalism.github.io/Mellow/privacy/)

## License and notices

- No project-wide license has been chosen for this repository yet, and nothing here should be read as granting one.
- The caption fonts in [`MellowApp/Resources/CaptionFonts/`](MellowApp/Resources/CaptionFonts/) are third-party works under the SIL Open Font License 1.1, and each family keeps its own `OFL.txt`.
- The built-in music is not distributed or licensed through this repository.
- Apple, the Apple logo, iPhone, and App Store are trademarks of Apple Inc.
