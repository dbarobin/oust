# The window of the disk image, for dmgbuild. It writes the layout itself and needs no Finder.
import os

app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
icon = "assets/logo/oust.icns"
background = "assets/dmg/background.png"  # with background@2x.png next to it
format = "ULFO"
filesystem = "HFS+"
window_rect = ((240, 200), (640, 400))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 128
text_size = 13
icon_locations = {os.path.basename(app): (170, 185), "Applications": (470, 185)}
