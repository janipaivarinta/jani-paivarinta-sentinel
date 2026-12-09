# Jani Päivärinta Sentinel

![Sentinel’s macOS menu bar and LawfulRAT scan details](docs/sentinel-github-preview.png)

Sentinel is a native macOS menu bar app that checks for known LawfulRAT
indicators. It scans at launch, after wake, and every 15 minutes while running.
The interface follows the macOS language preference, with Finnish and English
available and English as the fallback.

## Requirements

- Apple silicon Mac running macOS 13 Ventura or later
- Swift 6 and the macOS SDK (Xcode or Command Line Tools) to build from source

## Install and use

1. Extract the release ZIP and move **Jani Päivärinta Sentinel.app** to **Applications**.
2. Open the app and allow notifications if you want banners for new findings.
3. Click the shield in the menu bar. Choose **Scan Now** to run a check or
   **Show scan details** to view findings and unreadable locations. Enable
   **Open at Login** if you want Sentinel to start automatically.

The build script signs the app ad hoc for local use. A release for public
distribution can use Developer ID signing and Apple notarization.

## Detection scope

The LawfulRAT rule checks known paths for the update-service directory,
LaunchAgents and keylogger files in the signed-in user's home directory.
It looks for a named update-service reference in `.zshrc` and the three
documented Git hooks. It checks for the specific helper inside
`SystemInstall.app` in the user and system Applications folders.
The indicator list comes from [Jamf's LawfulRAT analysis](https://www.jamf.com/blog/lawfulrat-macos-rat/).

A finding identifies a matching indicator for investigation. A clean result
applies to the locations and indicators checked. Sentinel is read-only and
works offline. Its scope is local file indicators. It does not scan running
processes, inspect other accounts, or remove files.

## Build from source

From the repository root, run:

```sh
./build.sh
```

Open `build/Jani Päivärinta Sentinel.app`. If the branded logo is available
under `Assets/`, the build embeds it as the application icon. To build
a release without the branded icon:

```sh
SENTINEL_WITH_LOGO=0 ./build.sh
```

## Add a detection rule

Implement `MalwareCheck` in `Scanner.swift` and register it in the
`checks` array in `main.swift`. The current result messages name LawfulRAT.
When adding a second rule, include the rule name with each finding and update
the localized scan summaries and notifications. Keep new strings in both
`Resources/en.lproj` and `Resources/fi.lproj`.

## License and logo

The software and documentation are available under the [MIT License](LICENSE).
The logo and derived application icon are excluded from the MIT License.
See [Logo rights](Assets/NOTICE.md). When publishing the project to GitHub
or Gitea, omit the branded PNG and any branded build unless you have
permission to redistribute the artwork.
