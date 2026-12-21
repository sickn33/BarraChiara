"""Install into an empty temporary home. Verify that upgrades require explicit removal."""
import os
from pathlib import Path
import tempfile
import subprocess

with tempfile.TemporaryDirectory(prefix="BarraChiara install ") as home:
    env = {**os.environ, "HOME": home}
    subprocess.run(["./install.sh"], env=env, check=True)
    app = Path(home) / "Applications/BarraChiara.app"
    binary = app / "Contents/MacOS/BarraChiara"
    assert os.access(binary, os.X_OK)
    original = binary.read_bytes()
    retry = subprocess.run(["./install.sh"], env=env, capture_output=True)
    assert retry.returncode != 0 and b"already exists" in retry.stderr
    assert binary.read_bytes() == original
    subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
    print("Fresh install and overwrite protection passed")
