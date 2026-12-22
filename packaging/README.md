# Packaging the public beta

Build on Apple silicon running macOS 27.3.x with Apple Command Line Tools. Use a fresh extraction of the published source ZIP and verify its SHA-256 against the release. All paths below start in the repository root.

```sh
mkdir -p build/packages
python3 -m venv build/packages/tools
source build/packages/tools/bin/activate
python3 -m pip install dmgbuild==2.0.0
gh release download v0.4.0-beta.3 --pattern 'BarraChiara-0.4.0-beta.3.zip' --pattern SHA256SUMS --dir build/packages
(cd build/packages && shasum -a 256 -c SHA256SUMS && unzip -q BarraChiara-0.4.0-beta.3.zip)
packaging/make-dmg.sh build/packages/BarraChiara-0.4.0-beta.3 build/packages/BarraChiara-0.4.0-beta.3-arm64.dmg
(cd build/packages && shasum -a 256 BarraChiara-0.4.0-beta.3-arm64.dmg > BarraChiara-0.4.0-beta.3-arm64.dmg.sha256)
```

The app and disk image are ad hoc signed. This provides a local integrity check. It does not authenticate the developer or provide Apple notarization. Gatekeeper can block the downloaded build. Keep the warning, release source and digest available together. Rebuilding the disk image can produce a different digest.

The packager mounts its output read-only without opening Finder. It verifies the Applications shortcut, layout files, architecture, bundle ID and signatures, then compares both the mounted bundle and a temporary copy with the original build. To inspect an existing DMG, run `packaging/check-dmg.sh path/to/file.dmg path/to/original/BarraChiara.app`.

The Homebrew formula uses the same source ZIP. Update its version, URL and SHA-256 together. Run `brew test sickn33/barrachiara/barrachiara` after installing the formula on a test Mac with no copy in /Applications. The test uses a temporary home and verifies that the installer refuses to overwrite an existing app.
