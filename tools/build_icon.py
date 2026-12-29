#!/usr/bin/env python3
"""The Deriba icon. Writes the Icon Composer document:  python3 tools/build_icon.py [document]        (default: AppIcon.icon)
A sticking plaster joins the two ends of a broken network cable. The plaster is the stem of a D and the cable is its bowl; the cable ends shimmer through the plaster.
On the plaster's pad is an Ethernet port, dark like the tile. The hole of the D stays empty and round: nothing in the middle may look like a cross.
Edge light and shadow come from Apple's renderer. The light stays inside each part ("inside"): outside it leaves a hard dark line on whatever lies below, broken
wherever two edges meet. Units: 1024 x 1024, y down. After a change run tools/export.sh, which makes every other file."""
import json, math, os, shutil, sys
from types import SimpleNamespace as Sizes
U = 8                                   # sizes are steps of 8 px, so every straight edge is sharp at 1024, 512 and 256 px; most are Fibonacci numbers of steps (3 5 13 21 34), so parts relate as 1.62 to 1
SIZES = Sizes(
    a=148,                              # the D fills a square, this far from every edge of the tile
    w=34*U, cable=21*U,                 # width of the plaster, thickness of the cable. Half their difference is the rim of plaster round the cable ends
    pad=(26*U, 26*U), pad_r=6*U,        # the plaster's square pad, with 4 steps of orange on either side
    port=(21*U, 13*U), latch=(13*U, 5*U), contacts=[3*U, 9*U, 15*U], contact=(3*U, 5*U),       # opening of a wall port: three contacts at the top, as wide as their gaps (four are too thin for the Dock), latch below
    dot=36, holes=[(0, -42), (36, 21), (-36, 21)],                      # holes about the centre of each cable end: an even triangle, one hole's width between them
    gap=4*U, tip=12)                    # one-colour mark: between plaster and cable, and the radius of the corners which that gap cuts
def fitted(t):
    """The sizes for a tile t px wide (an even number): every edge on a whole px, so that little icons are sharp too; fitted(1024) is SIZES. The port keeps its shape and the pad a frame
    of 1 px round it, for which it may grow as wide as the plaster. What would be thinner than a px is left out: the contacts below 42, the holes below 28."""
    px, s = 1024/t, SIZES; near = lambda v, least=0: max(least, round(v/px))
    like = lambda n, v, most=t: min(most, 2*round((v/px-n % 2)/2)+n % 2)                                # the nearest number that is odd or even like n, so that parts stay centred
    apart = lambda v: math.copysign(int(abs(v)/px+.6)*px, v)                                            # rounds up from .4 on, or neighbouring holes would touch
    a, cable, rim = near(s.a), near(s.cable), near((s.w-s.cable)/2, 1); w = cable+2*rim; hole = t-2*a-w-cable
    bw, bh = like(w, s.port[0], w-2), max(2, like(0, s.port[1]+s.latch[1], hole-4)); lw = like(bw, s.latch[0], bw-2); lh = near(s.latch[1]) if lw else 0
    c = like(bw, s.contact[0]) or 2; gap = (bw-3*c)//4; first = (bw-3*c)//2-gap
    return Sizes(a=a*px, w=w*px, cable=cable*px, pad=(max(bw+2, like(w, s.pad[0], w))*px, max(bh+2, like(0, s.pad[1], hole-2))*px), pad_r=s.pad_r,
        port=(bw*px, (bh-lh)*px), latch=(lw*px, lh*px), contacts=[(first+i*(c+gap))*px for i in range(3)] if gap > 0 else [], contact=(c*px, near(s.contact[1])*px),
        dot=max(s.dot, 1.13*px), holes=[(apart(i), apart(j)) for i, j in s.holes] if t >= 28 else [], gap=near(s.gap, 1)*px, tip=s.tip)
EASE = .35                              # over how much of its radius a line goes from straight to bent: a half circle set straight onto a line shows a knob
TILE, TILE_DARK = ("#41444e", "#1a1c21"), ("#2b2d34", "#111216")
PLASTER, SHIMMER = ("#ff9f35", "#ff7e14"), ("#ffe2b8", .22)              # solid orange: see-through orange turns brown over a dark tile, so the cable ends are a light layer of their own
CABLE, CABLE_DARK, PAD, DOTS = ("#ffffff", "#e3e8f0"), ("#ffffff", "#dfe5ee"), ("#fff3e2", "#ffe6c7"), "#fff0dc"
PORT, PORT_DARK = ("#1d1f24", "#34373f"), ("#17181c", "#2e3038")          # light comes from above, so an opening is darkest under its upper edge

# An outline is a closed list of points (x, y, direction in which the line passes there).
def outline(points):
    """the path through the points: straight where the direction stays the same, else a curve. A corner is one point listed with two directions"""
    n = lambda *v: " ".join("%g" % round(i+0., 2) for i in v); d = "M"+n(*points[0][:2])
    for (x, y, a), (u, v, b) in zip(points, points[1:]+points[:1]):
        turn, far = (b-a+math.pi) % math.tau-math.pi, math.hypot(u-x, v-y)
        if far < .005: continue
        if abs(turn) < 1e-6: d += "L"+n(u, v); continue
        h = 4/3*math.tan(turn/4)*far/(2*math.sin(turn/2)); d += "C"+n(x+h*math.cos(a), y+h*math.sin(a), u-h*math.cos(b), v-h*math.sin(b), u, v)
    return d+"Z"
def beside(points, off): return [(x+off*math.sin(a), y-off*math.cos(a), a) for x, y, a in points]            # the line `off` to the left
def back(points): return [(x, y, a+math.pi) for x, y, a in points[::-1]]                                    # the same line the other way round
def mirrored(points): return back([(x, 1024-y, -a) for x, y, a in points])                                  # its lower twin, still clockwise
def half_turn(size, quarter, x, y, n=6000):
    """A line that turns back on itself, `size` across: it goes right, down and back left (each quarter turns that by 90 degrees), and (x, y) is the middle of its outermost
    edge. Its bend grows from nothing and fades again over EASE. n+1 close points"""
    S, E = math.pi+EASE, EASE; turn = lambda s: s*s/2/E if s < E else s-E/2 if s < S-E else math.pi-(S-s)**2/2/E
    p, q, line = 0, 0, [(0, 0, 0)]
    for i in range(n): a = turn((i+.5)*S/n); p += math.cos(a); q += math.sin(a); line.append((p, q, turn((i+1)*S/n)))
    k = size/q; far = max(p for p, *_ in line)*k; c, s = [(1, 0), (0, 1), (-1, 0), (0, -1)][quarter]
    return [(x+(p*k-far)*c-(q*k-size/2)*s, y+(p*k-far)*s+(q*k-size/2)*c, a+quarter*math.pi/2) for p, q, a in line]
def some(line, first=0, n=12):
    """as few points of a close line as its curves need, from point `first` on"""
    return [line[first+round((len(line)-1-first)*i/n)] for i in range(n+1)]
def fillet(pts):
    """[(x, y, radius)] with right angles only -> closed path with circular corners"""
    d = ""
    for i, (x, y, r) in enumerate(pts):
        a, b = pts[i-1], pts[(i+1) % len(pts)]; la, lb = math.hypot(a[0]-x, a[1]-y), math.hypot(b[0]-x, b[1]-y)
        ua, ub = ((a[0]-x)/la, (a[1]-y)/la), ((b[0]-x)/lb, (b[1]-y)/lb); left = ua[0]*ub[1]-ua[1]*ub[0] < 0
        d += "%s%g %gA%g %g 0 0 %d %g %g" % ("L" if d else "M", x+ua[0]*r, y+ua[1]*r, r, r, left, x+ub[0]*r, y+ub[1]*r)
    return d+"Z"
def smooth(x, y, w, h, r):
    """a rectangle with Apple's continuous corners, which set in little by little, instead of quarter circles"""
    a, b, c, d, e, f, g = (r*k for k in (1.528665, 1.08849296, .86840694, .63149379, .07491139, .37282383, .16905956)); out = ""
    for ox, oy, ix, iy in ((x+w, y, 1, 0), (x+w, y+h, 0, 1), (x, y+h, -1, 0), (x, y, 0, -1)):         # each corner, and the direction in which the outline reaches it; it leaves turned right
        at = lambda *pairs: " ".join("%.2f %.2f" % (ox-ix*back-iy*on, oy-iy*back+ix*on) for back, on in pairs)
        out += ("L" if out else "M")+at((a, 0))+"C"+at((b, 0), (c, 0), (d, e))+"C"+at((f, g), (g, f), (e, d))+"C"+at((0, c), (0, b), (0, a))
    return out+"Z"
def paths(p=SIZES):
    """the path of every part; the last one is the cable of the one-colour mark, which ends a gap before the plaster"""
    a, z, x = p.a, 1024-p.a, p.a+p.w/2; right, rim = a+p.w, (p.w-p.cable)/2; t, low = a+rim, a+rim+p.cable        # the cable's upper edge, and the edge between it and the hole
    bow = some(half_turn(1024-2*t-p.cable, 0, z-p.cable/2, 512)); outer, inner = beside(bow, p.cable/2), back(beside(bow, -p.cable/2))
    end, cap = some(half_turn(p.cable, 2, t, t+p.cable/2)), half_turn(p.w, 3, x, a)                            # left end of the cable, upper end of the plaster
    leaves = lambda off, y: next(i for i in range(len(cap)//2, len(cap)) if beside(cap[i:i+1], off)[0][1] >= y)   # where the line `off` outside the cap passes this height on its right
    cut = some(cap, leaves(0, t)); over = end+[(cut[0][0], t, 0)]+cut+[(right, low, math.pi/2), (right, low, math.pi)]
    i = leaves(p.gap+p.tip, t+p.tip); tip, face = beside(cap[i:i+1], p.gap+p.tip)[0], back(beside(some(cap, i), p.gap))
    face = [(right+p.gap+p.tip, low, math.pi), (right+p.gap, low-p.tip, -math.pi/2)]+face+[(tip[0], t, 0)]
    dots = [(x+i, m*(x-a+j)+(a if m > 0 else z)) for m in (1, -1) for i, j in p.holes]; r = p.dot/2
    out = {"cable": outline(outer+mirrored(end)+inner+end), "plaster": outline(some(cap)+mirrored(some(cap))), "cable_ends": outline(over)+outline(mirrored(over)),
           "pad": smooth(x-p.pad[0]/2, 512-p.pad[1]/2, *p.pad, p.pad_r), "holes": "".join(outline([(u, v-r, 0), (u+r, v, math.pi/2), (u, v+r, math.pi), (u-r, v, -math.pi/2)]) for u, v in dots)}
    (w, h), (lw, lh), (cw, ch) = p.port, p.latch, p.contact; y = 512-(h+lh)/2; L, R, s, b = x-w/2, x+w/2, y+h, y+h+lh; top = [(L, y, 12)]          # corners 12, 6 and 3
    for c in p.contacts: top += [(L+c, y, 3), (L+c, y+ch, 6), (L+c+cw, y+ch, 6), (L+c+cw, y, 3)]
    out["port"] = fillet(top+[(R, y, 12), (R, s, 12)]+([(x+lw/2, s, 6), (x+lw/2, b, 6), (x-lw/2, b, 6), (x-lw/2, s, 6)] if lw else [])+[(L, s, 12)])
    return out | {"cable_apart": outline(outer+mirrored(face)+inner+face)}
def mark(p=SIZES): d = paths(p); return "".join(d[k] for k in ("cable_apart", "plaster", "pad", "holes", "port"))        # one colour, one path (even-odd): pad and holes are open, the port is filled again
def reach(p=SIZES): c = 512-p.a-p.w/2; return math.hypot(c, c)+p.w/2                                 # how far the drawing reaches from the middle of the tile

def colour(h, a): return "extended-srgb:"+",".join("%.5f" % (int(h[i:i+2], 16)/255) for i in (1, 3, 5))+",%.5f" % a
def fill(v, a=1.):
    if isinstance(v, str): return {"solid": colour(v, a)}
    return {"linear-gradient": [colour(v[0], a), colour(v[1], a)], "orientation": {"start": {"x": .5, "y": 0}, "stop": {"x": .5, "y": 1}}}
def layer(name, light, dark, tinted, a=1., glass=True):
    return {"image-name": name+".svg", "name": name, "glass": glass, "fill-specializations": [{"value": fill(light, a)}, {"appearance": "dark", "value": fill(dark, a)}, {"appearance": "tinted", "value": fill(tinted, a)}]}
def group(name, layers, shadow=0, light="inside"):
    return {"name": name, "layers": layers, "lighting": "individual", "specular": light, "shadow": {"kind": "neutral" if shadow else "none", "opacity": shadow or .5}, "translucency": {"enabled": False, "value": .5}}
def svg(*d, view="0 0 1024 1024", paint=None):
    """paths as an SVG picture. In a colour, `paint`: where parts of a path lie over each other they are open, filled, open and so on (even-odd)"""
    look = ' fill="%s" fill-rule="evenodd"' % paint if paint else ""
    return '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="%s">%s</svg>' % (view, "".join('<path%s d="%s"/>' % (look, i) for i in d))
def write(path, p=SIZES, tile=None, cable=None):
    """the Icon Composer document. For export_generic.py: p, the sizes for a small tile; tile, a plain tile in one colour; cable, other colours for the cable, then without edge light,
    because a lit edge on a dark cable fades into a light page and looks blurred"""
    d = paths(p); shutil.rmtree(path, ignore_errors=True); os.makedirs(path+"/Assets")
    pad = [layer("6_port", PORT, PORT_DARK, "#4a4a4a", 1., False), layer("5_holes", DOTS, DOTS, "#ffffff", .95, False), layer("4_pad", PAD, PAD, "#ffffff")]
    plaster = [layer("3_cable_ends", SHIMMER[0], SHIMMER[0], "#ffffff", SHIMMER[1], False), layer("2_plaster", PLASTER, PLASTER, ("#8f8f8f", "#6e6e6e"))]
    wire = [layer("1_cable", cable or CABLE, CABLE_DARK, ("#d8d8d8", "#b9b9b9"))]
    groups = [group("Pad", pad), group("Plaster", plaster, .7), group("Cable", wire, .45, "inside" if not cable else False)]                 # top first
    for g in groups:
        g["layers"] = [l for l in g["layers"] if d[l["name"][2:]]]
        for l in g["layers"]:
            with open("%s/Assets/%s.svg" % (path, l["name"]), "w") as f: f.write(svg(d[l["name"][2:]]))
    doc = {"fill": fill(tile)} if tile else {"fill-specializations": [{"value": fill(TILE)}, {"appearance": "dark", "value": fill(TILE_DARK)}]}
    with open(path+"/icon.json", "w") as f: json.dump(doc | {"groups": groups, "supported-platforms": {"circles": ["watchOS"], "squares": "shared"}}, f, indent=1)
if __name__ == "__main__": write(sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "AppIcon.icon"))
