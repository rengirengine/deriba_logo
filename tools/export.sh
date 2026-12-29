#!/bin/zsh
# Make every logo file from tools/build_icon.py: the Icon Composer document, Apple renders, logos, Android, Linux/BSD, GitHub/GitLab and
# the preview sheets. It takes less than half a minute. tools/update_apps.sh then copies the icon into the Mac app and the website.
set -e
cd "${0:A:h}/.."
export PYTHONDONTWRITEBYTECODE=1
ICTOOL="/Applications/Icon Composer.app/Contents/Executables/ictool" DOC=AppIcon.icon R=apple/renders
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
mkdir -p $R logos github-gitlab preview
python3 tools/build_icon.py "$DOC"
for t in compose social sheet generic_sheet; do python3 tools/export_generic.py tool $t >/dev/null & done; wait       # compiled once, on first use
BIN=$(dirname "$(python3 tools/export_generic.py tool compose)"); COMPOSE=$BIN/compose

# rendered several times as large and averaged down: at its final size a picture has broken dark dashes along the edges of the glass
render() { "$ICTOOL" "$DOC" --export-image --output-file "$TMP/$1-$2-$3.png" --platform $1 --rendition $2 --width 1024 --height 1024 --scale $3 >/dev/null }
jobs=()
for look in Default Dark TintedLight TintedDark ClearLight ClearDark; do
  { render iOS $look 4 && "$COMPOSE" shrink "$TMP/iOS-$look-4.png" $R/iOS-$look.png 1024 && cp $R/iOS-$look.png $R/macOS-$look.png } & jobs+=($!)       # both systems draw it alike (compared)
done
{ render watchOS Default 4 && "$COMPOSE" shrink "$TMP/watchOS-Default-4.png" $R/watchOS-Default.png 1024 } & jobs+=($!)
for job in $jobs; do wait $job; done          # one at a time, so that a failed one stops the script
python3 tools/export_generic.py & jobs=($!)
{ render iOS Default 8 && "$COMPOSE" shrink "$TMP/iOS-Default-8.png" logos/deriba-4096.png 4096 } & jobs+=($!)
python3 tools/export_generic.py picture "$TMP/480.png" 480 & jobs+=($!)
cp $R/iOS-Default.png logos/deriba-1024.png
cp $R/iOS-Default.png github-gitlab/deriba-github-1024.png
"$COMPOSE" shrink "$TMP/iOS-Default-4.png" github-gitlab/deriba-gitlab-256.png 256
for job in $jobs; do wait $job; done
"$BIN/social" "$TMP/480.png" github-gitlab/deriba-github-social-1280x640.png F2EEE6 480
"$BIN/social" "$TMP/480.png" github-gitlab/deriba-github-social-1280x640-dark.png 0C0D10 480

"$BIN/sheet" preview/overview.png 4 420 $(for r in iOS-{Default,Dark,TintedLight,TintedDark,ClearLight,ClearDark} macOS-Default watchOS-Default; do echo "$r=$R/$r.png"; done)
"$BIN/generic_sheet" . preview/generic-overview.png >/dev/null
rm -f apple/Deriba-Apple-Icon.zip; cp -R "$DOC" "$TMP/Deriba.icon"; (cd "$TMP" && zip -qrXD out.zip Deriba.icon -x '*.DS_Store'); mv "$TMP/out.zip" apple/Deriba-Apple-Icon.zip
echo "exported the Deriba icon"
