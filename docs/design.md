# How BarraChiara works

## Scope

The 0.4 beta targets macOS 27.3.x on Apple silicon. The system preference formats it reads are undocumented. The installer checks the OS and architecture. The app declines new changes outside macOS 27.3.x. A point update can still break compatibility.

1. [Storage.m](../src/Storage.m) reads activity from `com.apple.universalaccess`. The app compares the preference service with the disk view. Missing activity data or a disagreement suspends hiding.
2. [Policy.m](../src/Policy.m) requires Live Activities to be off for every reported active client. Manual mode also requires each client to match a saved identity. The optional **Follow macOS Live Activities** mode includes current and future eligible clients with Live Activities off. A different team for a manually saved bundle still requires review. Each key combines a bundle ID and a team ID supplied by macOS. This is a match on reported metadata, without independent code-signature verification. Previously selected inactive apps remain removable.
3. A change targets the `AXVisualSupportAgent` entry in Control Center’s serialized `trackedApplications` array. The app journals the old value, checks for intervening changes, writes the merged array through CFPreferences and reads it back. The array has no atomic compare-and-swap operation. Avoid other tools that change the same setting.
4. [Main.m](../src/Main.m) responds to file changes, system notifications and wake events. A 15-second timer checks for missed changes. Two delayed checks cover transitions from a recent blue Live Activity to the white indicator. After a wake or unlock, the activity list can be unavailable for several seconds. The controller waits for a verified selection and leaves the indicator available while the menu rebuilds. After 1.2 seconds it checks all active apps again. Another screen lock cancels the pending change. Rendering and system activity timestamps can lag.

## Storage and recovery

macOS may request the Control Center container’s **Preferences** directory and the **com.apple.universalaccess.plist** file. The app needs write access to the first and reads the second. It does not need Full Disk Access. Cancel if the prompt points elsewhere.

Local state lives under `~/Library/Application Support/io.github.sickn33.BarraChiara/`. The directory holds `selection.plist` (selected identities, selection mode and login choice), optional access bookmarks, a lock file and `restore.plist` while a change needs to be reversible. A damaged selection file may be preserved separately for recovery. No activity history is stored by the app.

If the process crashes, the last menu setting can persist. Reopen the same build. If it starts silently, open it again, restore access if prompted and choose **Restore and Quit**. Keep the journal until restoration succeeds. An unreadable journal requires manual review. Avoid deleting preferences, disabling system protections or resetting all Control Center settings.

For a local status check, run the installed binary.

```sh
"$HOME/Applications/BarraChiara.app/Contents/MacOS/BarraChiara" --check
```

This reports the login item, availability of activity data, menu entry count and journal presence. It exits with 2 for unsupported or unavailable data and 1 on an error. It may refresh a stale access bookmark. It cannot verify what is drawn on screen.

## Validation boundary

On macOS 27.3 (26C62), the public beta was built locally and tested with synthetic domains, two example apps in an AppKit panel, a new client switching Live Activities off and on, force termination and recovery. The installer was exercised in a temporary home. Earlier development builds were also checked against the live menu on one Mac. The public beta still needs independent reports across Macs, actual reboots, sleep and wake cycles and future point releases.
