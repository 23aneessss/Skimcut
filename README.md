<p align="center">
  <img src="docs/assets/skimcut-banner.png" width="100%" alt="Skimcut — One clip at a time">
</p>

<p align="center">
  <img src="docs/assets/skimcut-icon.png" width="96" height="96" alt="Skimcut app icon">
</p>

<h1 align="center">Skimcut</h1>

<p align="center">
  Instagram and YouTube on iPhone, without the endless short-video swipe.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-3325B8?style=flat-square" alt="iOS 17 or later">
  <img src="https://img.shields.io/badge/UI-SwiftUI-3325B8?style=flat-square" alt="SwiftUI">
  <img src="https://img.shields.io/badge/browser-WebKit-1B1536?style=flat-square" alt="WebKit">
</p>

## Overview

Skimcut has two buttons: Instagram and YouTube. Each opens the mobile site in an in-app browser with filters for short videos. You can open the Reel a friend sent you, watch it, then get back to the conversation.

| | What you can use | What Skimcut limits |
| --- | --- | --- |
| **Instagram** | Messages, Stories, search, and a Reel you choose to open | The Reels discovery entry is hidden. Swiping to another Reel stops playback and returns you to the previous page. |
| **YouTube** | Home, search, channels, and regular videos | Shorts entries and shelves are hidden. Direct Shorts links are blocked. |

The filters apply inside Skimcut. Instagram and YouTube still handle their own sign-ins, and WebKit keeps the sessions on your device. Skimcut has no separate account or backend.

## Run locally

You need a Mac with Xcode and an iPhone simulator. The app targets **iOS 17 or later**.

```sh
git clone https://github.com/23aneessss/Anti-Scroll.git
cd Anti-Scroll
open Skimcut/Skimcut.xcodeproj
```

Select the **Skimcut** scheme, choose an iPhone simulator, and press **⌘R**. To run it on an iPhone, select your development team under **Signing & Capabilities**, then select the connected phone as the run destination.

## Project notes

- [Development guide](Skimcut/README.md) for the Xcode project, signing, and local test fixtures.
- [Validation log](Skimcut/VALIDATION.md) for tested behavior and limits. Instagram and YouTube can change their web interfaces.
- [Visual identity](branding/skimcut/README.md) for the mascot, palette, and app icon.
