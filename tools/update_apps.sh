#!/bin/zsh
# Copy the finished icon into the projects beside this folder: the Mac app (its Icon Composer document and the picture for builds without an
# app bundle) and the website. Run it after tools/export.sh. It changes these three files only and commits nothing.
set -e
cd "${0:A:h}/.."
APP=../deriba_macos WEB=../deriba_cloud/web/public
rsync -a --delete --exclude .DS_Store AppIcon.icon/ $APP/AppStore/AppIcon.icon/
python3 -B tools/export_generic.py picture $APP/Sources/Deriba/App/AppIcon.png 412 412 512        # with macOS's margin
python3 -B tools/export_generic.py picture $WEB/logo.png 56 112                                   # the pages show it 28 wide: 56 px on most screens, half the picture (sharpest of six sizes tried in browsers)
echo "updated the Mac app and the website"
