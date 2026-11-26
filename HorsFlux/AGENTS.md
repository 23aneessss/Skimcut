# Working on Hors Flux

Build and test this independent personal iOS app. The user authorized proceeding without access to paid SocialLite screens. Direct inspection of SocialLite iOS is supplementary research. Preserve the distinction between our passing tests, documented vendor behavior and reverse-engineered Android observations.

- Keep the plain SwiftUI and WebKit target compatible with a Personal Team.
- Use independently written rules. Keep secrets, messages and cookies out of logs.
- Filter exact supported hosts. Keep authentication routes untouched.
- Cover route changes and direct URLs alongside CSS-hidden controls.
- Keep regular messages, search, video controls, comments and scrolling usable.
- Test platform rules in WebKit fixtures and verify actual account behavior manually on an iPhone.
- Describe unsupported and unverified behavior accurately. Current Instagram policy blocks all Reels, including links received in DMs.
- Keep the visual board a proposal until the user chooses it. The current native interface is a technical prototype.
- Use the included Xcode project. Regenerate with XcodeGen only after changing the project specification.
- Current V1 scope (user correction, November 23): keep normal Instagram and YouTube homes, hide Reels/Shorts discovery buttons and keep blocking endless short-video routes. Do not restore messages-only or search-only defaults. The prototype's saved feed-off switches are intentionally ignored in the V1 UI; preserve WebKit account data when updating the app.
- Current testing constraint: the user explicitly stopped physical-iPhone discovery and installation. Work and test only in the iOS simulator on macOS. Do not run device discovery, pairing, signing or physical-device installation commands unless the user explicitly asks to resume that work.
- Latest user direction (November 25): pause testing, builds and account-registration/device-installation attempts; continue coding. Snapchat is requested in conversations-only mode, without Stories, Spotlight or other discovery surfaces. Keep its integration explicitly experimental and unverified until the user asks to resume validation. The previous 14 passing tests apply only to the pre-Snapchat V1.
- Subsequent explicit request (November 25): rebuild and launch on the physical iPhone. The current version including Snapchat compiled, installed and launched successfully. This request authorized that build/install only; account creation and functional testing remain paused. Do not call Snapchat verified merely because the build and launch succeeded.
- November 26 Snapchat bug report: focused signed-out simulator reproduction found the mobile landing page; standard WKWebpagePreferences desktop mode then produced Snapchat's explicit unsupported-browser page (computers only). The desktop trial was removed. Snapchat now opens a native availability explanation, not BrowserScreen, and remains unavailable. Its login is not fixed. Do not spoof another browser or collect credentials to get around this limitation. No physical-device installation or full test suite was run for this fix.
