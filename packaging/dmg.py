"""Finder layout used by dmgbuild. Supply the verified app and background with -D."""
from pathlib import Path

app = Path(defines["app"]).resolve()
files = [str(app)]
symlinks = {"Applications": "/Applications"}
format = "UDZO"
filesystem = "HFS+"
icon = str(app / "Contents/Resources/BarraChiara.icns")
background = str(Path(defines["background"]).resolve())
window_rect = ((160, 140), (640, 388))
icon_locations = {"BarraChiara.app": (170, 202), "Applications": (470, 202)}
icon_size = 108
text_size = 14
