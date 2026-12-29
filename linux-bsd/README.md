# Deriba icon for Linux and BSD

A freedesktop `hicolor` icon set, 16 to 512 px. Install it into the icon theme
directory, keeping the folder layout:

| System  | Directory                          |
|---------|------------------------------------|
| Linux   | `/usr/share/icons/hicolor/`        |
| FreeBSD, OpenBSD, DragonFly | `/usr/local/share/icons/hicolor/` |
| NetBSD (pkgsrc) | `/usr/pkg/share/icons/hicolor/` |
| one user | `~/.local/share/icons/hicolor/`   |

Then refresh the cache with `gtk-update-icon-cache -f -t <that-dir>` and name the icon in
the app's `.desktop` file as `Icon=deriba`. If the app has a reverse-DNS ID
(for example `org.example.Deriba`), rename the files to match it.

`tools/export.sh` makes these files from `AppIcon.icon`.
