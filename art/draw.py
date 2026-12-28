#!/usr/bin/env python3
"""Draws card.png: the lit marquee of the Atari Tetris cabinet, 258x108."""
import math, os
from PIL import Image, ImageDraw
W, H = 258, 108
L = [0, 36, 72, 109, 145, 182, 218, 255]
def c(s): return tuple(L[int(k)] for k in s)          # '730' -> level per channel
BAY = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
def bay(x, y): return (BAY[y & 3][x & 3] + .5) / 16
def ramp(cols, t, x, y):
    t = max(0, min(len(cols) - 1.001, t * (len(cols) - 1)))
    i = int(t)
    return c(cols[min(i + (t - i > bay(x, y)), len(cols) - 1)])

im = Image.new('RGB', (W, H)); px = im.load()
X0, Y0, X1, Y1 = 26, 8, 231, 75                       # the lit panel, inclusive
CX = 128.5
def put(x, y, s):                                     # clipped to the panel
    if X0 <= x <= X1 and Y0 <= y <= Y1: px[x, y] = c(s)
def rect(x0, y0, x1, y1, s):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1): put(x, y, s)

# ---------------------------------------------------------------- wall, floor
def boxdist(x, y):
    dx = max(X0 - 3 - x, 0, x - X1 - 3); dy = max(Y0 - 3 - y, 0, y - Y1 - 3)
    return math.hypot(dx, dy)
for y in range(H):
    for x in range(W):
        if y < 82:
            px[x, y] = ramp(['113', '213', '313', '423'], max(0, 1 - boxdist(x, y) / 15) ** 1.4 * .9, x, y)
        else:
            u = (x - CX) / 112; v = (y - 87.5) / 6.5
            d = u * u * u * u + v * v
            px[x, y] = ramp(['001', '002'], (d - .35) / .8, x, y) if d < 1.2 else c('002')
            if y < 85 and abs(x - CX) < 108:              # the box lights the floor's back edge
                k = (1 - abs(x - CX) / 108) ** .5 * (85.5 - y) / 4
                if k > bay(x, y): px[x, y] = c('202')

# ------------------------------------------------------------------- housing
rect_ = lambda a, b, d, e, s: ImageDraw.Draw(im).rectangle((a, b, d, e), fill=c(s))
for hx in (58, 198):                                  # two hanging rods
    rect_(hx, 0, hx + 2, 4, '222'); rect_(hx, 0, hx, 4, '555'); rect_(hx - 2, 4, hx + 4, 4, '333')
rect_(X0 - 4, Y0 - 3, X1 + 4, Y1 + 3, '000')
rect_(X0 - 3, Y0 - 3, X1 + 3, Y0 - 3, '444')
rect_(X0 - 3, Y0 - 2, X1 + 3, Y0 - 2, '222')
rect_(X0 - 4, Y0 - 2, X0 - 4, Y1 + 2, '333')
rect_(X0 - 3, Y0 - 1, X0 - 2, Y1 + 1, '111')
rect_(X1 + 2, Y0 - 1, X1 + 3, Y1 + 1, '111')
rect_(X0 - 3, Y1 + 2, X1 + 3, Y1 + 2, '222')
rect_(X0 - 1, Y0 - 1, X1 + 1, Y0 - 1, '300')          # light on the inner lip
rect_(X0 - 1, Y1 + 1, X1 + 1, Y1 + 1, '420')
rect_(X0 - 1, Y0, X0 - 1, Y1, '410'); rect_(X1 + 1, Y0, X1 + 1, Y1, '410')

# ----------------------------------------------------------------------- sky
SKY = ['700', '700', '710', '720', '730', '741', '751', '752', '762']
def sky(x, y): return ramp(SKY, (y - Y0) / (Y1 - Y0), x, y)
for y in range(Y0, Y1 + 1):
    for x in range(X0, X1 + 1): px[x, y] = sky(x, y)

# ----------------------------------------------------------------- cathedral
cath = set()                                          # pixels of the building
def b(x, y, s):
    if X0 <= x <= X1 and Y0 <= y <= Y1: px[x, y] = c(s); cath.add((x, y))
def brect(x0, y0, x1, y1, s):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1): b(x, y, s)

def tower(x0, x1, y0, y1, cols=('100', '200', '310', '420')):
    """A round brick tower, lit from the left."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            u = (x - x0 + .5) / (x1 - x0 + 1)
            t = 1 - abs(u - .3) * 1.25
            px_ = ramp(cols, t, x, y)
            b(x, y, '000'); px[x, y] = px_
def band(x0, x1, y, a, d):
    for x in range(x0, x1 + 1): b(x, y, a if (x - x0) & 1 else d)
def window(x, y, h, trim='641'):
    brect(x - 1, y, x + 1, y + h, trim); brect(x, y + 1, x, y + h, '000'); b(x - 1, y, '310'); b(x + 1, y, '310')

def onion(cx, y0, y1, r, paint):
    """Onion dome: point at y0, widest at about 60 %, tucked in at y1."""
    n = y1 - y0
    pts = [(0, .04), (.10, .11), (.20, .38), (.32, .76), (.44, .95), (.6, 1), (.76, .96), (.9, .82), (1, .64)]
    for y in range(y0, y1 + 1):
        t = (y - y0) / n
        for (a, p), (d, q) in zip(pts, pts[1:]):
            if a <= t <= d: hw = p + (q - p) * (t - a) / (d - a); break
        hw *= r
        for x in range(math.ceil(cx - hw - .2), math.floor(cx + hw + .2) + 1):
            u = max(-1, min(1, (x - cx) / (hw + .5)))
            b(x, y, paint(math.asin(u), u, t, x, y))
def spire(cx, y0, y1):
    for y in range(y0, y1 + 1): b(cx, y, '763')
    b(cx - 1, y0 + 2, '763'); b(cx + 1, y0 + 2, '763')

def swirl(a, u, t, x, y):                             # green and orange
    s = math.sin(a * 4.2 - t * 7.5)
    lit = 1 - abs(u + .35)
    if s > .1: return '374' if lit > .75 else '253' if lit > .35 else '131'
    return '752' if lit > .75 else '530' if lit > .35 else '310'
def ribs(a, u, t, x, y):                              # pale blue ribs
    k = abs(a) / 1.5708 * 4.4
    lit = 1 - abs(u + .35)
    if k % 1 < .62: return '777' if lit > .72 else '567' if lit > .35 else '245'
    return '245' if lit > .5 else '023'
def ruby(a, u, t, x, y):                              # crimson with green
    s = math.sin(a * 4.5 + t * 9)
    lit = 1 - abs(u + .35)
    if s > .35: return '253' if lit > .6 else '121'
    return '611' if lit > .78 else '401' if lit > .35 else '200'
def lattice(a, u, t, x, y):                           # gold scales
    lit = 1 - abs(u + .35)
    if (x + y) % 4 == 0 or (x - y) % 4 == 0: return '241' if lit > .4 else '120'
    return '763' if lit > .7 else '641' if lit > .35 else '420'

# the central tent tower
for y in range(Y0, 66):
    hw = min(9.5, 4 + (y - Y0) * .33)
    for x in range(math.ceil(141 - hw), math.floor(141 + hw) + 1):
        u = (x - 141) / hw
        b(x, y, '420' if u < -.2 else '310' if u < .5 else '200')
for y, xs in ((9, (139, 143)), (13, (137, 141, 145)), (17, (136, 140, 144))):
    for x in xs:                                      # rows of small arches
        for dx, dy, s in ((-1, 1, '763'), (0, 0, '763'), (1, 1, '652'), (0, 1, '136'), (0, 2, '136'), (-1, 2, '763'), (1, 2, '530')):
            b(x + dx, y + dy, s)
band(133, 149, 21, '763', '310')
for x in (136, 140, 144): window(x, 23, 7)

tower(92, 108, 28, 66); tower(114, 131, 24, 66); tower(146, 160, 30, 66); tower(163, 178, 26, 66)
brect(84, 50, 184, 66, '200'); brect(109, 33, 113, 50, '100'); brect(161, 33, 162, 50, '100')
band(115, 130, 25, '763', '310'); band(114, 131, 28, '641', '200')
band(164, 177, 26, '763', '310'); band(93, 107, 28, '763', '310')
onion(101, 11, 28, 11.4, swirl); spire(101, 8, 12)
onion(122.5, 9, 25, 11.4, ribs); spire(122, 8, 9); spire(123, 8, 9)
onion(153, 17, 30, 8.4, lattice); spire(153, 12, 18)
onion(170.5, 9, 26, 10, ruby); spire(170, 8, 9)

# lower walls, seen between and under the letters
for x0, x1 in ((93, 107), (115, 130), (147, 159), (164, 177)):
    band(x0, x1, 42, '641', '310'); band(x0, x1, 49, '130', '241')
    for x in range(x0 + 3, x1 - 1, 5): window(x, 33, 6); window(x, 53, 7)
brect(86, 65, 182, 65, '641'); brect(86, 66, 182, 75, '310')
for x in range(150, 180, 10):                         # the porch arches
    brect(x, 67, x + 8, 75, '641'); brect(x + 2, 69, x + 6, 75, '100'); brect(x + 3, 68, x + 5, 68, '100')
    brect(x + 2, 73, x + 6, 73, '420')
# bushes and the plinth
for cx, cy, r in ((93, 73, 6), (101, 70, 6), (109, 72, 6), (138, 73, 5), (145, 72, 5)):
    for y in range(cy - r, 76):
        for x in range(cx - r, cx + r + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r + 1:
                k = (x * 3 + y * 5 + (x * y * 7 + x * x) % 5) % 9 + (y - cy > 1)
                b(x, y, '253' if k < 2 and y < cy + 2 else '131' if k < 5 else '021')
brect(115, 65, 133, 66, '641'); brect(117, 67, 131, 75, '420'); brect(117, 67, 118, 75, '530')
brect(120, 69, 128, 74, '021'); brect(121, 70, 127, 70, '253'); brect(122, 72, 126, 72, '142')

# a warm rim of light around the building
for (x, y) in list(cath):
    for dx, dy in ((-1, 0), (1, 0), (0, -1)):
        q = (x + dx, y + dy)
        if q not in cath and X0 <= q[0] <= X1 and Y0 <= q[1] <= Y1: px[q] = c('751' if y < 34 else '763')

# -------------------------------------------------- the blocks and their gaps
def cells(rows, x, y, n=5):
    return [(x + i * n, y + j * n) for j, r in enumerate(rows) for i, k in enumerate(r) if k == '#']
def block(x, y, col, n=5):
    base, hi, lo = col
    rect(x, y, x + n - 1, y + n - 1, base)
    rect(x, y, x + n - 2, y, hi); rect(x, y, x, y + n - 2, hi)
    rect(x + 1, y + n - 1, x + n - 1, y + n - 1, lo); rect(x + n - 1, y + 1, x + n - 1, y + n - 1, lo)
def piece(rows, x, y, col, n=5):
    q = cells(rows, x, y, n)
    for a, d in q: rect(a - 1, d - 1, a + n, d + n, '000')
    for a, d in q: block(a, d, col)
GOLD = ('751', '776', '530'); LIME = ('562', '776', '240'); GREY = ('444', '777', '222'); RED = ('610', '752', '300')
COL = {'g': GOLD, 'l': LIME, 's': GREY, 'r': RED}
def stack(rows, x, y, n=5):
    """The pile: a letter is a cell's colour, a dot is empty."""
    q = {(x + i * n, y + j * n): k for j, r in enumerate(rows) for i, k in enumerate(r) if k != '.'}
    for a, d in q: rect(a - 1, d - 1, a + n, d + n, '000')
    for (a, d), k in q.items(): block(a, d, COL[k])
stack(['ss..........',
       'ssgg..l.....',
       'lggrrlll.gg.',
       'lllrrssssgg.'], 26, 56)
stack(['.......ll',
       '.....ssll',
       '.g..ssrrr',
       'gggllll.r'], 187, 56)

# ------------------------------------------------------------------- letters
def path(d):
    """M/L/Q/C path to a polygon."""
    t = d.replace(',', ' ').split(); pts = []; i = 0
    while i < len(t):
        k = t[i]; n = {'M': 1, 'L': 1, 'Q': 2, 'C': 3}[k]
        v = [(float(t[i + 1 + 2 * j]), float(t[i + 2 + 2 * j])) for j in range(n)]; i += 1 + 2 * n
        if n == 1: pts += v; continue
        p = [pts[-1]] + v
        for s in range(1, 17):
            q = p; f = s / 16
            while len(q) > 1: q = [(a[0] + (e[0] - a[0]) * f, a[1] + (e[1] - a[1]) * f) for a, e in zip(q, q[1:])]
            pts += q
    return pts
T = ['M 7 0 L 84 0 L 79 24 Q 75 16 59 16 L 59 86 Q 59 97 66 100 L 21 100 Q 28 97 28 86 L 28 16 Q 9 16 0 24']
E_ = ['M 0 0 L 64 0 L 64 23 Q 58 16 48 16 L 37 16 L 37 41 L 48 41 Q 56 41 61 34 L 61 64 Q 56 57 48 57 L 37 57 L 37 84 L 54 84 Q 68 84 77 73 L 71 100 L 0 100 Q 7 97 7 88 L 7 12 Q 7 3 0 0']
YA = ['M 89 0 L 42 0 C 13 0 0 12 0 29 C 0 44 10 53 25 56 L -13 100 L 20 100 L 51 60 L 52 60 L 52 86 Q 52 97 46 100 L 89 100 Q 82 97 82 86 L 82 14 Q 82 3 89 0',
      'M 52 14 L 46 14 C 36 14 31 20 31 30 C 31 41 38 47 52 47']
I_ = ['M 0 0 L 45 0 Q 38 3 38 14 L 38 86 Q 38 97 45 100 L 0 100 Q 7 97 7 86 L 7 14 Q 7 3 0 0']
S = ['M 74 2 C 62 -1 48 -1 40 0 C 14 1 2 14 2 30 C 2 46 14 54 32 61 C 48 67 54 71 54 77 C 54 84 46 86 36 86 C 22 86 8 80 0 71 L 5 98 C 14 100 24 101 36 101 C 66 101 85 88 85 68 C 85 52 72 44 54 37 C 38 31 32 28 32 23 C 32 17 40 14 48 14 C 58 14 67 18 74 25']
LX, LY, LH = 44, 30, 35
SS = 8
cov = Image.new('L', (W * SS, H * SS)); cd = ImageDraw.Draw(cov)
x = 0
for g, adv in ((T, 86), (E_, 80), (T, 99), (YA, 92), (I_, 49), (S, 85)):
    for n, p in enumerate(g):
        cd.polygon([((LX + (x + a) * LH / 100) * SS, (LY + d * LH / 100) * SS) for a, d in path(p)], fill=0 if n else 255)
    x += adv
cv = cov.resize((W, H), Image.BOX).load()
ink = {(x, y) for y in range(H) for x in range(W) if cv[x, y] >= 128}
for (x, y) in ink:
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1): put(x + dx, y + dy, '000')
for (x, y) in ink: put(x + 1, y + 2, '000') if (x + 1, y + 2) not in ink else None
for y in range(H):
    for x in range(W):
        if (x, y) in ink:
            up, dn = (x, y - 1) in ink, (x, y + 1) in ink
            put(x, y, '775' if not up else '740' if not dn else '761')
        elif cv[x, y] > 70: put(x, y, '430')

# falling pieces in front
piece(['.#', '##', '#.'], 31, 14, GOLD)
piece(['###', '.#.'], 208, 16, LIME)

im.save(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'card.png'))
