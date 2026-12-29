# Deriba launcher icon for Android

Copy `res/` into your module's `src/main/res/` (merge with what is there) and set `android:icon="@mipmap/ic_launcher"` and `android:roundIcon="@mipmap/ic_launcher_round"` on `<application>` in the manifest.

- `mipmap-anydpi-v26/`: adaptive icon (Android 8+) with a gradient background, the D as the foreground, and a monochrome layer for themed icons (Android 13+)
- `drawable/ic_launcher_background.xml`: the background as a vector gradient
- `mipmap-*dpi/`: foreground and monochrome layers (108 dp), plus square and round icons (48 dp) for Android 7 and older
- `play-store-512.png`: the icon for the Play Console (Google Play rounds the corners itself)

`tools/export.sh` makes these files from `AppIcon.icon`.
