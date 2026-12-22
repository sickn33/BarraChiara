![BarraChiara, a native menu bar utility for macOS](brand/banner.png)

# BarraChiara — Hide the white macOS menu bar icon

**How do I remove the pointer and stacked windows icon on macOS 27.3?** If the blue pill turns into a white icon after you turn off Live Activities, you are seeing the **System & App Protection Override** indicator. [BarraChiara](https://sickn33.github.io/BarraChiara/) hides that white icon for apps you choose. You can select them manually or let BarraChiara follow your macOS Live Activities settings.

Choose BarraChiara if you want to keep control of each app’s Live Activities in System Settings. It matches both the bundle ID and team ID reported by macOS, starts with an empty selection and does not request Accessibility control or Full Disk Access.

[Install the beta](#install-the-beta) · [Watch the demo](#watch-barrachiara-in-29-seconds) · [Identify the icon](https://sickn33.github.io/BarraChiara/#identify) · [Compare tools](#barrachiara-vs-disbar-vs-nolive) · [How it works](docs/design.md) · [Release notes](CHANGELOG.md)

> **Public beta · Apple silicon · macOS 27.3.x**
> Hiding the indicator removes a visual reminder that an app may be controlling your Mac. Choose only apps you trust. macOS can report activity late. Keep the indicator visible if you rely on it for safety.

## Watch BarraChiara in 29 seconds

https://github.com/user-attachments/assets/7713908a-309f-4d4b-8420-144a02e271d4

[Watch with English captions](https://sickn33.github.io/BarraChiara/#demo) · [Open the MP4](https://sickn33.github.io/BarraChiara/media/BarraChiara.mp4)

## Why is there a blue pill with a number on my Mac?

A pointer over stacked windows, sometimes with a number such as **2**, can appear while apps use System & App Protection Override. Check the apps macOS lists before changing anything. An unexpected app deserves a permissions review. A microphone dot, camera dot or Now Playing icon is a different indicator.

**Blue pill** — In System Settings → Privacy & Security → System & App Protection Override, open the info panel for each app you recognize and turn off Live Activities if you want to dismiss the blue item.

**White icon still there** — Use BarraChiara to hide the fallback only while every reported active app meets the conditions below. Reopen it and choose **Restore and Quit** to undo its change.

## What changes in the menu bar?

| What macOS reports | What BarraChiara does |
| --- | --- |
| In manual mode, every active app is selected and has Live Activities off | Hides the white fallback icon |
| In manual mode, a new, unselected app becomes active | Requests the original indicator setting |
| In follow mode, every active app is eligible and has Live Activities off | Hides the white icon, including for newly eligible apps |
| A saved app changes teams, an app lacks an eligible ID or Live Activities are on | Leaves the original setting in place or restores it |
| No activity or unreadable activity data | Attempts to restore the previous setting |

The utility starts with **nothing selected**. It discovers eligible apps on your Mac. It never grants control of your Mac, switches off blue Live Activities or changes camera and microphone settings.

## BarraChiara vs Disbar vs NoLive

| If your priority is… | Consider | What to know |
| --- | --- | --- |
| Hiding just the white icon for selected apps while keeping your existing Live Activities settings | **BarraChiara** | Native selection panel, Homebrew, DMG or source ZIP for Apple silicon on 27.3.x. Reads the Live Activities list without writing it. |
| A ready-made Mac download with controls for both the pill and the fallback | [Disbar](https://github.com/stuible/disbar#features) | Also has trusted apps. Offers a DMG and three indicator modes. |
| Managing both indicators from Terminal | [NoLive](https://github.com/syscl/NoLive#install) | Includes command-line controls for the Live Activity opt-out list and the menu bar entry. |

Compared on December 21, 2026 using the linked project documentation. [BarraChiara’s decision logic](src/Policy.m) and [preference access](src/Storage.m) are open for review. Avoid running multiple utilities that change the same setting.

## Install the beta

Use **Apple silicon and macOS 27.3.x**. Choose one method. This beta is signed ad hoc and **has no Apple notarization**. If you have an earlier copy, [restore and remove it first](https://github.com/sickn33/BarraChiara#how-do-i-uninstall-or-upgrade).

### Homebrew · recommended

With Homebrew and Apple’s Command Line Tools installed, paste this line into Terminal. The [formula](https://github.com/sickn33/BarraChiara/blob/main/Formula/barrachiara.rb) checks the source ZIP’s SHA-256, compiles locally and provides a helper that copies the app to `~/Applications`. It refuses to overwrite an existing copy.

```sh
brew tap sickn33/barrachiara https://github.com/sickn33/BarraChiara.git && brew install sickn33/barrachiara/barrachiara && barrachiara-install
```

Open `~/Applications/BarraChiara.app` and choose your apps.

### DMG · prebuilt

**Gatekeeper can block this download.** The app has no Developer ID signature. If macOS blocks it, use a local build or consult [Apple’s guidance](https://support.apple.com/en-us/102445).

[Download the Apple silicon DMG](https://github.com/sickn33/BarraChiara/releases/download/v0.4.0-beta.4/BarraChiara-0.4.0-beta.4-arm64.dmg) · [SHA-256](https://github.com/sickn33/BarraChiara/releases/download/v0.4.0-beta.4/BarraChiara-0.4.0-beta.4-arm64.dmg.sha256)

Open the disk image, drag **BarraChiara** to **Applications**, eject the image and open the installed copy. No compiler is needed.

### Source ZIP · without Homebrew

[Download the source ZIP](https://github.com/sickn33/BarraChiara/releases/download/v0.4.0-beta.4/BarraChiara-0.4.0-beta.4.zip) · [SHA-256](https://github.com/sickn33/BarraChiara/releases/download/v0.4.0-beta.4/SHA256SUMS)

Extract the ZIP and open Terminal in its folder. With Apple’s Command Line Tools or Xcode installed, run `./install.sh` and open `~/Applications/BarraChiara.app`. The installer builds locally and refuses to overwrite an existing copy.

## Choose your apps

<img align="right" width="300" src="docs/panel.png" alt="BarraChiara’s native panel with two sample apps selected, their team IDs, and Open at login unchecked">

1. Use the app that triggers the indicator. In **System Settings → Privacy & Security → System & App Protection Override**, open its info panel and switch off **Live Activities** if you want to hide the blue item.
2. Open **BarraChiara** while the app is active. Check its bundle ID and team ID. The image shows two fictional examples.
3. Select apps you trust or check **Follow macOS Live Activities** to include all eligible apps with Live Activities off. Optionally check **Open at login**, then click **Enable**. If prompted, select only the file or folder named in the dialog.
4. Reopen the installed copy of BarraChiara from Finder or Spotlight to change your selection. Opening its panel temporarily restores the original setting.

<br clear="right">

## Frequently asked questions

### Can BarraChiara include new apps automatically?

Yes. **Follow macOS Live Activities** is off by default. When enabled, it includes eligible apps whose Live Activities you already turned off. For each new app, turn off Live Activities in System Settings once. You can skip the second selection in BarraChiara. Turning Live Activities back on makes the app ineligible. Switch back to manual mode to use your saved list again.

### Why is the blue pill still there?

BarraChiara only manages the white fallback icon. Check Live Activities for each active app. macOS may keep the blue pill visible for over a minute after another app stops. Give it time to settle.

### Why does the white icon briefly return after unlocking my Mac?

macOS can take several seconds to report which apps are active. Starting with beta 3, BarraChiara waits for that list and checks it again as the menu returns. The indicator stays available if the list is missing or includes an app outside your chosen rules. If it stays visible, reopen BarraChiara to check the app list and Live Activities settings.

### Why is my app missing?

The list comes from current macOS activity. Trigger the activity, close the panel and reopen it. The beta accepts a dotted bundle identifier and a ten-character team identifier. Path-only tools and apps with missing identifiers are excluded. If an app changes developer teams, review its new identity before selecting it again.

### Can I remove the icon permanently with one Terminal command?

BarraChiara needs a background process to notice when a different app becomes active. A one-time preference change cannot make that decision for each new app. For automatic startup, enable **Open at login**.

The process watches for changes and checks periodically. It adds no Dock or menu bar icon. **Open at login** uses the [macOS login item service](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp) and starts off unchecked.

### Does it collect data?

The app has no analytics, update service or network client. It keeps selected identifiers, your selection mode, local access bookmarks, login preference and a restoration record on your Mac. See [storage and recovery](docs/design.md#storage-and-recovery).

### How do I uninstall or upgrade?

Reopen the running app and choose **Restore and Quit**. This clears your selection, removes its login item and restores the original menu setting. If a restore fails, keep the app and recovery files and [follow the recovery steps](docs/design.md#storage-and-recovery). After a successful restore, move the app to Trash. Check both `/Applications` and `~/Applications` before switching methods. For an upgrade, install the new version and select your apps again.

If you used Homebrew, remove its build with `brew uninstall sickn33/barrachiara/barrachiara` after removing the installed app. To upgrade instead, run `brew update && brew upgrade sickn33/barrachiara/barrachiara && barrachiara-install` after restoring and removing the previous copy. Homebrew manages the build separately from the copy in your Applications folder.

## Development

Built with Objective-C, AppKit and ServiceManagement. Run `./build.sh` to build without installing, then `./tests/run.sh` for isolated preference and policy tests. See [contributing](CONTRIBUTING.md) for the complete test plan and [security reporting](SECURITY.md) for private reports.

## Credits and license

BarraChiara adapts the menu preference format from [NoLive v26.12.21](https://github.com/syscl/NoLive/releases/tag/v26.12.21) by **syscl and NoLive contributors**. This independent project adds an opt-in app selection policy, native settings panel and restore journal. Distributed under [GPL-3.0-only](LICENSE). Keep the original [NOTICE](NOTICE) with redistributions.

The artwork draws on the *Kyoto dusk* palette in [Damir Sokolovsky’s gradient collection](https://x.com/heydamir/status/2127852614994075657/photo/4).

The site serves [Uncut Sans](https://uncut.wtf/sans-serif/uncut-sans/) and [EB Garamond Italic](https://open-foundry.com/fonts/eb-garamond) locally. Both use the SIL Open Font License 1.1. See the [Uncut Sans](docs/fonts/UncutSans-OFL.txt) and [EB Garamond](docs/fonts/EBGaramond-OFL.txt) notices.

The demo features a new arrangement of Erik Satie’s *Gymnopédie No. 1*. [Salamander Grand Piano V3](https://tonejs.github.io/audio/salamander/) samples by Alexander Holm ([CC BY 3.0](https://creativecommons.org/licenses/by/3.0/)) were trimmed, retuned, filtered and blended with synthesized tones.
