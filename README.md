# The Deriba logo

A plaster joins the two ends of a broken network cable. The plaster is the straight stroke of a **D**, the cable is its curve, and on the plaster is an Ethernet port. This is the only current logo (since 29 December 2026).

| Folder | Contents |
|---|---|
| `AppIcon.icon` | the original; opens in Icon Composer and Xcode |
| `logos/` | finished pictures: the icon at 1024 and 4096 px, the mark without its tile for light and for dark backgrounds, and the mark in one colour |
| `apple/` | every look on iOS, macOS and watchOS, and the document as a zip |
| `android/`, `linux-bsd/`, `github-gitlab/` | the icon in the sizes of these platforms |
| `preview/` | overview sheets |
| `tools/` | the scripts that make all of this |

## Change the logo

1. Edit `tools/build_icon.py`. The hole of the D must stay empty and round, so that nothing in the middle looks like a cross. Keep sizes on the grid of 8 px: then edges are sharp in the large pictures, and `fitted` moves them to whole pixels in all others.
2. Run `tools/export.sh`. It makes every file again in less than a minute.
3. Run `tools/update_apps.sh`. It copies the icon into `deriba_macos` and into the website in `deriba_cloud`.
