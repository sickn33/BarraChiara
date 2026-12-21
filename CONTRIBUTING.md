# Contributing to BarraChiara

For a bug report, include the macOS version, chip, build tag, activity state and steps to reproduce. Describe whether you saw a blue Live Activity or the white indicator. Remove personal identifiers, preference data and unrelated menu items. Report sensitive problems [privately](SECURITY.md).

## Local verification

Use macOS 27.3.x on Apple silicon with Xcode or Command Line Tools and Python 3. Run from the repository root.

```sh
./build.sh
./tests/run.sh
python3 tests/install.py
python3 tests/panel.py
./tests/lifecycle.sh
```

The first command creates `dist/BarraChiara.app`. The policy and storage suite builds the fixture helper required by the panel and lifecycle tests. The install test uses a temporary home. The panel test **briefly displays two native dialogs** and clicks their controls with a simulated login service. Run it in an unlocked test session. The lifecycle test launches the test executable, terminates it, reopens it and samples its memory and CPU. Its numbers describe a synthetic workload. Keep generated output in ignored folders.

GitHub Actions checks source syntax, metadata, policy and synthetic preference I/O on a hosted Mac. The hosted runner does not validate the live macOS 27.3 UI. For a live test use a separate account, confirm the original visibility, check the selected and unselected cases, and finish with **Restore and Quit**. Test login, wake and recovery separately. Never upload real preference files.

Keep changes focused. Add tests for each new identity, restore or compatibility path. Preserve [NOTICE](NOTICE), document changes and retain the GPL-3.0-only license.
