# Coding agent handoff

Copy the instructions below into `AGENTS.md` in the future iOS repository. Keep the evidence report and build plan beside it under `docs/`. Update the relative links when moving the documents. This workspace contains research and a plan.

## Objective and first task

Build a personal iPhone app that independently reproduces verified SocialLite behavior. Read the [iOS evidence report](sociallite-ios-evidence.md) and [build plan](sociallite-ios-build-plan.md) before taking an implementation task.

Updated November 22, 2026. The user authorized independent development without access to paid SocialLite screens. Start with the [Hors Flux prototype](HorsFlux/README.md), its local instructions and passing tests. The mechanism is proven for Android and remains unverified for the exact SocialLite iPhone release. Keep that research open, but proceed with our own public WebKit implementation and tests. Do not claim exact SocialLite iOS implementation parity.

## Rules for implementation

- Keep the free personal target buildable under an Xcode Personal Team. Use SwiftUI and WebKit, start with iOS 17, and keep privileged capabilities in an optional configuration. Confirm API availability against the installed SDK and the deployment target.
- Build the smallest end-to-end flow for one milestone. Start with Instagram and YouTube. Each new service owns its hosts, routes, filters and fixtures. Keep selectors and route behavior out of SwiftUI views.
- Use public APIs and independently written rules and assets. Read decompiled observations as behavioral evidence. Do not copy shipped proprietary scripts, branding, paid feature gates, or vendor service endpoints into the app.
- Validate URLs structurally. Apply scripts only to supported main-frame origins and surfaces. Keep ordinary auth, challenges and two-factor flows untouched. Do not log or extract passwords, cookies, messages, search terms or raw account URLs.
- Handle CSS hiding and access rules independently. Test a blocked control and its direct route. Handle in-page transitions, repeated navigations, app restart, disabled settings, recovery and normal scrolling. Add a new match only with a positive fixture and a relevant negative example.
- Use a real-device check for anything involving account state, actual playback, signing, hardware permissions, system shielding or push. Simulator checks are appropriate for native UI, sample pages and navigation.
- Preserve user data through app updates. Keep settings and browser profiles distinct. When adding a schedule or allowance, record what consumes it, when it resets and how recovery behaves after relaunch.
- Preserve the evidence label in task notes and release claims. `android-only`, `vendor-documented`, and `inferred` cannot become `ios-direct` through a passing test of our own code.

## Repository layout

Create one Xcode project with a SwiftUI app target and a test target. Under the app target, keep the app entry point and screens in `App/`, navigation and WebKit code in `Browser/`, per-platform rules in `Rules/`, and local state in `Settings/`. Add `Focus/` only when the focus milestone starts. Keep local HTML fixtures beside tests. Add shield or widget extensions only in the entitled milestone.

## Definition of done for each change

1. Name the evidence row and the user-facing behavior being implemented.
2. Make the focused change and run the matching unit, fixture or simulator checks. Use Xcode’s Test action or the project’s `xcodebuild test` command with an installed iPhone simulator destination.
3. Record the live device check where required. Include the build, OS, platform, mode, exact steps and result, with sensitive details removed.
4. Record limitations separately from completed features. Mention any unverified paywall, plan variation, authentication or entitlement dependency.
