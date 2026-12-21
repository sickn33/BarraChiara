![BarraChiara, a native menu bar utility for macOS](brand/banner.png)

# BarraChiara for macOS

**Hide the white System & App Protection Override indicator for apps you choose.** BarraChiara is a small, open-source Mac utility for the icon that remains after you turn off an app’s blue Live Activity. When another app starts using the feature, BarraChiara attempts to restore your original menu bar setting.

[Install the beta](#install-the-beta) · [Italiano](docs/it.md) · [How it works](docs/design.md) · [Release notes](CHANGELOG.md)

> **Public beta · Apple silicon · macOS 27.3.x**
> Hiding the indicator removes a visual reminder that an app may be controlling your Mac. Choose only apps you trust. macOS can report activity late. Keep the indicator visible if you rely on it for safety.

## What changes in the menu bar?

| What macOS reports | What BarraChiara does |
| --- | --- |
| Only selected apps are active and their Live Activities are off | Hides the white fallback icon |
| A new app joins, even briefly | Requests the original indicator setting |
| An app changes team, lacks an eligible ID or still has Live Activities on | Leaves the original setting in place or restores it |
| No activity or unreadable activity data | Attempts to restore the previous setting |

The utility starts with **nothing selected**. It discovers eligible apps on your Mac. It never grants control of your Mac, switches off blue Live Activities or changes camera and microphone settings.

## Install the beta

Use an Apple silicon Mac running macOS 27.3.x with Apple's current Command Line Tools or Xcode. If needed, run `xcode-select --install` first and wait for setup to finish.

[Download the beta source ZIP](https://github.com/sickn33/BarraChiara/releases/tag/v0.4.0-beta.1), extract it, open Terminal in the extracted folder and run `./install.sh`. Alternatively, use Git.

```sh
git clone --depth 1 --branch v0.4.0-beta.1 https://github.com/sickn33/BarraChiara.git
cd BarraChiara
./install.sh
open "$HOME/Applications/BarraChiara.app"
```

The installer builds locally, signs the app ad hoc and copies it into your own Applications folder. It refuses to overwrite an existing copy. No administrator password or package manager is required. This beta ships as source and has no Apple notarization. [Apple’s guide to opening apps](https://support.apple.com/en-us/102445).

## Choose your apps

<img align="right" width="300" src="docs/panel.png" alt="BarraChiara’s native panel with two sample apps selected, their team IDs, and Open at login unchecked">

1. Use the app that triggers the indicator. In **System Settings → Privacy & Security → System & App Protection Override**, open its info panel and switch off **Live Activities** if you want to hide the blue item.
2. Open **BarraChiara** while the app is active. Check its bundle ID and team ID. The image shows two fictional examples.
3. Select the apps you recognize, optionally check **Open at login**, then click **Enable**. If prompted, select only the file or folder named in the dialog.
4. Reopen BarraChiara from Finder or Spotlight to change your selection. Opening its panel temporarily restores the original setting.

<br clear="right">

## Frequently asked questions

### Why is the blue pill still there?

BarraChiara only manages the white fallback icon. Check Live Activities for each active app. macOS may keep the blue pill visible for over a minute after another app stops. Give it time to settle.

### Why is my app missing?

The list comes from current macOS activity. Trigger the activity, close the panel and reopen it. The beta accepts a dotted bundle identifier and a ten-character team identifier. Path-only tools and apps with missing identifiers are excluded. If an app changes developer teams, review its new identity before selecting it again.

### Does it need to keep running?

Yes. One background process watches for changes and checks periodically. It adds no Dock or menu bar icon. **Open at login** uses the [macOS login item service](https://developer.apple.com/documentation/servicemanagement/smappservice/mainapp) and starts off unchecked.

### Does it collect data?

The app has no analytics, update service or network client. It keeps selected identifiers, local access bookmarks, login preference and a restoration record on your Mac. See [storage and recovery](docs/design.md#storage-and-recovery).

### How do I uninstall or upgrade?

Reopen the running app and choose **Restore and Quit**. This clears your selection, removes its login item and restores the original menu setting. If a restore fails, keep the app and recovery files and [follow the recovery steps](docs/design.md#storage-and-recovery). After a successful restore, move the app to Trash. For an upgrade, install the new version and select your apps again.

## Development

Built with Objective-C, AppKit and ServiceManagement. Run `./build.sh` to build without installing, then `./tests/run.sh` for isolated preference and policy tests. See [contributing](CONTRIBUTING.md) for the complete test plan and [security reporting](SECURITY.md) for private reports.

## Credits and license

BarraChiara adapts the menu preference format from [NoLive v26.12.21](https://github.com/syscl/NoLive/releases/tag/v26.12.21) by **syscl and NoLive contributors**. This independent project adds an opt-in app selection policy, native settings panel and restore journal. Distributed under [GPL-3.0-only](LICENSE). Keep the original [NOTICE](NOTICE) with redistributions.

The artwork draws on the *Kyoto dusk* palette in [Damir Sokolovsky’s gradient collection](https://x.com/heydamir/status/2127852614994075657/photo/4).
