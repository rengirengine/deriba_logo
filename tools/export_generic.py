#!/usr/bin/env python3
"""The copies of the Deriba icon that Icon Composer does not make: Android, Linux/BSD, the mark without its tile, and the mark in one colour.

    python3 tools/export_generic.py                               all of these (tools/export.sh runs it)
    python3 tools/export_generic.py picture OUT T [SIZE CANVAS]   the icon with Apple's tile, its edges sharp at a width of T px. SIZE: how wide
                                                                  the picture shall be; CANVAS: a larger transparent canvas around it
    python3 tools/export_generic.py tool NAME                     compile tools/NAME.swift, say where the program is

For every size build_icon.py moves the edges to whole pixels, and Icon Composer's own engine (ictool) renders the drawing on a black tile, several times
as large. compose.swift cuts it out along its outline, puts it on a plain tile in the icon's gradient, with the shape of the platform, and averages it down."""
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import build_icon as icon  # noqa: E402

ICTOOL = "/Applications/Icon Composer.app/Contents/Executables/ictool"
GROUND = {"bg": ",".join(icon.TILE), "span": "0.097656,0.902344"}     # Icon Composer spreads the gradient over the middle of the tile (measured)
INK = "#1f2126"                           # the mark in one colour
CABLE_ON_LIGHT = ("#4a4d57", "#24262d")   # without the tile a white cable would vanish on a white page
MARK = 4 / 3                              # without the tile the drawing may fill the picture

# Android: a 108 dp canvas. Launchers show the middle 72 dp, which is the Apple tile, and never cut into a circle of 66 dp.
A_CANVAS, A_VISIBLE, A_SAFE = 108, 72, 66
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
A_LEGACY = 44                             # icons before Android 8: 2 of 48 dp free on every side
L_TILE, L_SIZES = 112 / 128, (16, 22, 24, 32, 48, 64, 96, 128, 256, 512)      # hicolor icons sit a little inside their canvas


def tool(name):
    """compile tools/<name>.swift once into the temporary folder"""
    src, exe = os.path.join(HERE, name + ".swift"), os.path.join(tempfile.gettempdir(), "deriba-logo-tools", name)
    os.makedirs(os.path.dirname(exe), exist_ok=True)
    if not os.path.exists(exe) or os.path.getmtime(exe) < os.path.getmtime(src):
        subprocess.run(["swiftc", "-O", src, "-o", exe], check=True)
    return exe


def even(v):
    """the nearest even number of px: with it, drawing and tile stay centred on whole pixels"""
    return 2 * int(v / 2 + .5)


def run(*args):
    subprocess.run([str(a) for a in args], check=True, stdout=subprocess.DEVNULL)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)


def render(name, t, **options):
    """Icon Composer's picture of the icon for a tile of t px: a whole number of times as large, so that every edge stays between two pixels"""
    icon.write(name + ".icon", icon.fitted(t), **options)
    width = t * max(1, round(1024 / t))
    run(ICTOOL, name + ".icon", "--export-image", "--output-file", name + ".png", "--platform", "iOS", "--rendition", "Default",
        "--width", width, "--height", width, "--scale", 1 if t <= 112 else 2 if t <= 224 else 4)
    return name + ".png"


def picture(out, t, size=None, canvas=None):
    """the icon with Apple's tile, its edges sharp at a width of t px"""
    with tempfile.TemporaryDirectory(prefix="deriba-export-") as work:
        run(tool("compose"), "shrink", render(os.path.join(work, "icon"), t), out, size or t, canvas or size or t)


def one_colour(t, part, paint):
    """the mark in one colour as an SVG with a single path; the tile, which is left out, would be `part` of the picture's width"""
    side = 1024 / part
    return icon.svg(icon.mark(icon.fitted(t)), view=f"{(1024 - side) / 2:g} {(1024 - side) / 2:g} {side:g} {side:g}", paint=paint)


BACKGROUND_XML = """<?xml version="1.0" encoding="utf-8"?>
<!-- Background of the Deriba launcher icon: the gradient of the tile over the middle of the visible 72 dp, as on the Apple icon. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:aapt="http://schemas.android.com/aapt"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path android:pathData="M0,0h108v108h-108z">
        <aapt:attr name="android:fillColor">
            <gradient
                android:type="linear"
                android:startX="54"
                android:startY="{y0:.2f}"
                android:endX="54"
                android:endY="{y1:.2f}"
                android:startColor="#FF{c0}"
                android:endColor="#FF{c1}"
                android:tileMode="clamp" />
        </aapt:attr>
    </path>
</vector>
"""
ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@drawable/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
"""


def main():
    android, res, hicolor, logos = (os.path.join(ROOT, p) for p in ("android", "android/res", "linux-bsd/hicolor", "logos"))
    sets = [(512, None, [(android + "/play-store-512.png", 512, "square")]),                                       # Google Play rounds the corners itself
            (even(1024 * MARK), None, [(logos + "/deriba-mark-for-dark-backgrounds.png", 1024, "none")]),
            (even(1024 * MARK), CABLE_ON_LIGHT, [(logos + "/deriba-mark-for-light-backgrounds.png", 1024, "none")])]
    sets += [(even(n * L_TILE), None, [(f"{hicolor}/{n}x{n}/apps/deriba.png", n, "squircle")]) for n in L_SIZES]
    mono = []
    for name, times in DENSITIES.items():
        folder, visible, canvas = f"{res}/mipmap-{name}/", even(A_VISIBLE * times), even(A_CANVAS * times)
        assert icon.reach(icon.fitted(visible)) * A_VISIBLE / 1024 <= A_SAFE / 2, "a launcher's round mask would cut into the drawing"
        sets.append((visible, None, [(folder + "ic_launcher_foreground.png", canvas, "none")]))
        sets.append((even(A_LEGACY * times), None, [(folder + "ic_launcher.png", round(48 * times), "squircle"), (folder + "ic_launcher_round.png", round(48 * times), "circle")]))
        mono.append((visible, folder + "ic_launcher_monochrome.png", canvas))

    with tempfile.TemporaryDirectory(prefix="deriba-export-") as work, ThreadPoolExecutor(4) as pool:
        def export(i, t, cable, pictures):
            base, jobs, parts = os.path.join(work, str(i)), [], icon.paths(icon.fitted(t))
            write(base + ".svg", icon.svg(parts["cable"], parts["plaster"]))
            for out, size, shape in pictures:
                jobs += ["--", out, size, f"shape={shape}", f"tile={t / size}", *(f"{k}={v}" for k, v in GROUND.items())]
            run(tool("compose"), "tile", render(base, t, tile="#000000", cable=cable), base + ".svg", *jobs[1:])

        def export_mono(t, out, canvas):
            svg = os.path.join(work, f"mono-{t}.svg")
            write(svg, one_colour(t, A_VISIBLE / A_CANVAS, "#fff"))
            run(tool("compose"), "svg", svg, out, canvas)

        for job in [pool.submit(export, i, *s) for i, s in enumerate(sets)] + [pool.submit(export_mono, *m) for m in mono]:
            job.result()

    top = (A_CANVAS - A_VISIBLE) / 2
    y0, y1 = (top + float(v) * A_VISIBLE for v in GROUND["span"].split(","))
    write(res + "/drawable/ic_launcher_background.xml", BACKGROUND_XML.format(y0=y0, y1=y1, c0=icon.TILE[0][1:].upper(), c1=icon.TILE[1][1:].upper()))
    for name in ("ic_launcher", "ic_launcher_round"):
        write(f"{res}/mipmap-anydpi-v26/{name}.xml", ADAPTIVE_XML)
    write(logos + "/deriba-monochrome.svg", one_colour(1024, MARK, INK) + "\n")


if __name__ == "__main__":
    what, args = (sys.argv + [""])[1], sys.argv[2:]
    if what == "tool":
        print(tool(args[0]))
    elif what == "picture":
        picture(args[0], *map(int, args[1:]))
    else:
        main()
