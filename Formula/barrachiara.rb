class Barrachiara < Formula
  desc "Hide the white macOS Protection Override icon for selected apps"
  homepage "https://sickn33.github.io/BarraChiara/"
  url "https://github.com/sickn33/BarraChiara/releases/download/v0.4.0-beta.3/BarraChiara-0.4.0-beta.3.zip"
  version "0.4.0-beta.3"
  sha256 "08874e9c80abf5aba93b2ebcff0d8a0c2a0e77fd9d3e55f7c6b45133fefcfeec"
  license "GPL-3.0-only"

  depends_on arch: :arm64
  depends_on :macos

  def install
    odie "BarraChiara requires macOS 27.3.x" unless MacOS.full_version.to_s.match?(/\A27\.3(?:\.|\z)/)

    system "./build.sh"
    libexec.install "dist/BarraChiara.app"
    (bin/"barrachiara-install").write <<~EOS
      #!/bin/bash
      set -euo pipefail
      case "$(sw_vers -productVersion)" in
        27.3|27.3.*) ;;
        *) echo "BarraChiara requires macOS 27.3.x." >&2; exit 1 ;;
      esac
      app="BarraChiara.app"
      dest="$HOME/Applications"
      for dir in "$dest" /Applications; do
        if [[ -e "$dir/$app" || -L "$dir/$app" ]]; then
          echo "An app already exists at $dir/$app. Follow the upgrade guide before replacing it." >&2
          exit 1
        fi
      done
      mkdir -p "$dest"
      stage="$(mktemp -d "$dest/.BarraChiara.XXXXXXXX")"
      trap 'rm -rf -- "$stage"' EXIT
      /usr/bin/ditto "#{opt_libexec}/$app" "$stage/$app"
      /usr/bin/codesign --verify --deep --strict "$stage/$app"
      /bin/mv -n "$stage/$app" "$dest/"
      [[ ! -e "$stage/$app" ]] || exit 1
      echo "Installed. Open $dest/$app to choose apps."
    EOS
  end

  def caveats
    <<~EOS
      Run barrachiara-install to copy the local build to ~/Applications.
      This beta is ad hoc signed and not notarized. Select only apps you trust.
      Before upgrading or uninstalling, choose Restore and Quit, then remove
      the copy in Applications. Homebrew only manages the build in its Cellar.
    EOS
  end

  test do
    system bin/"barrachiara-install"
    app = testpath/"Applications/BarraChiara.app"
    assert_path_exists app/"Contents/MacOS/BarraChiara"
    system "/usr/bin/codesign", "--verify", "--deep", "--strict", app
    assert_match "already exists", shell_output("#{bin}/barrachiara-install 2>&1", 1)
  end
end
