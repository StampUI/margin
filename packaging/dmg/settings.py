# The disk image window: size, picture and where the icons sit. Read by dmgbuild, see scripts/release.sh.
import os

here = defines["here"]  # noqa: F821, given by dmgbuild
app = defines["app"]  # noqa: F821

files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents/Resources/AppIcon.icns")
format = "UDZO"
filesystem = "HFS+"

background = os.path.join(here, "background.tiff")
# The title bar takes 32 of the 472. People who show the path bar lose another 28 at the bottom, so nothing sits there.
window_rect = ((240, 240), (680, 472))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 112
text_size = 13
arrange_by = None
# Centres of the icons. The arrow and the light in background.html are drawn around them.
icon_locations = {"Margin.app": (190, 200), "Applications": (534, 200)}
