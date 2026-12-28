# Skimcut development

See the [project README](../README.md) for the overview and setup. Skimcut is a SwiftUI iPhone app with a WebKit browser and local JavaScript filters. It targets iOS 17 or later.

## Project layout

| Path | Purpose |
| --- | --- |
| [Sources](Sources/) | SwiftUI home screen, browser controller, and navigation policy |
| [Rules](Rules/) | JavaScript and CSS filters for the supported mobile sites |
| [Assets.xcassets](Assets.xcassets/) and [Resources](Resources/) | App icon, launch artwork, and launch storyboard |
| [Tests](Tests/) and [UITests](UITests/) | Navigation policy, WebKit fixtures, and simulator gestures |
| [VALIDATION.md](VALIDATION.md) | Device and site checks, test reports, and known limits |

## Build and test

Open [Skimcut.xcodeproj](Skimcut.xcodeproj) with Xcode and select the **Skimcut** scheme. The generated project is checked in. Use [XcodeGen](https://github.com/yonaskolb/XcodeGen) after editing [project.yml](project.yml), for example to add resources to the target or change the app version.

```sh
# From the repository root
xcodegen generate --spec Skimcut/project.yml
```

Select an iPhone simulator and use **Product → Test** (⌘U) to run the suite. Debug builds support the `--hf-reel-fixture` launch argument, which loads a local WebKit test page backed by a nonpersistent store. Launch without the argument to use the real sites.

For a physical iPhone, use a development team and a bundle identifier permitted by your provisioning profile. Reuse the same identifier when updating an existing installation to preserve its local WebKit data.

The [validation log](VALIDATION.md) records which behaviors have been tested on real sites. Voice-message recording and sending on Instagram remain unverified.
