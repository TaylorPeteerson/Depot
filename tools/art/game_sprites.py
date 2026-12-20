# Generates the game's sprite sheets (Depot). Original art, drawn in code.
import sys; sys.path.insert(0, '/home/user/art')
from px import *
import numpy as np
from PIL import Image

OUTDIR = sys.argv[1] if len(sys.argv) > 1 else '/home/user/art/game'
PAINT = ('#ff00ff', '#c000c0')   # company paint (lit, shade) -> mask
COAT = ('#00ffff', '#00b4b4')    # courier coat / vest -> mask
SKIN, SKIND = '#efbf92', '#d29a73'
HAT, HATD, HATL = '#7a4b2e', '#5a3522', '#9a6640'
SHIRT, SHIRTD = '#efe0bf', '#d9c7a0'
PANTS, PANTSD = '#5e5a6e', '#4d4a5c'
BOOT = '#4a3328'
HORSE_COATS = [  # chestnut, grey, black
    (('#b0693a', '#8c4f2b', '#c98650'), '#4a3226'),
    (('#8b8580', '#6e6864', '#a9a39c'), '#3d3a3c'),
    (('#4a3c38', '#382c2a', '#62524c'), '#241c1a'),
]

def split_masks(im):
    """Return base (keys cleared), paint mask, coat mask from an RGBA image."""
    a = np.array(im).copy()
    base = a.copy(); pm = np.zeros_like(a); cm = np.zeros_like(a)
    for keys, m in ((PAINT, pm), (COAT, cm)):
        for k, val in zip(keys, (255, 196)):
            kc = np.array(hx(k))
            hit = np.all(a == kc, axis=2)
            m[hit] = (val, val, val, 255)
            base[hit] = (0, 0, 0, 0)
    return Image.fromarray(base), Image.fromarray(pm), Image.fromarray(cm)

def sheet(cells, cw, ch, name):
    """cells: list of rows of C canvases. Saves name.png (+ _paint/_coat when used)."""
    rows, cols = len(cells), max(len(r) for r in cells)
    big = Image.new('RGBA', (cols * cw, rows * ch), (0, 0, 0, 0))
    for j, row in enumerate(cells):
        for i, c in enumerate(row):
            big.alpha_composite(c.im, (i * cw, j * ch))
    base, pm, cm = split_masks(big)
    base.save(f'{OUTDIR}/{name}.png')
    if np.array(pm)[:, :, 3].any(): pm.save(f'{OUTDIR}/{name}_paint.png')
    if np.array(cm)[:, :, 3].any(): cm.save(f'{OUTDIR}/{name}_coat.png')

def flip(c):
    n = C(c.w, c.h); n.im = c.im.transpose(Image.FLIP_LEFT_RIGHT); n.d = ImageDraw.Draw(n.im); return n

def boxed(c, w, h, ox=0, oy=0):
    n = C(w, h); paste(n, c, ox, oy); return n

# ---------------- courier on foot (16x25), feet at the bottom ----------------
STEP = [(1, 0), (0, 0), (0, 1), (0, 0)]   # lifted leg (left, right)

def courier_down(f):
    s = C(16, 25); L, R_ = STEP[f]
    s.r(5,17,3,5-L,PANTS); s.r(9,17,3,5-R_,PANTSD)
    s.r(4,21-L,4,3,BOOT); s.r(9,21-R_,4,3,BOOT)
    s.r(4,10,9,8,SHIRT); s.r(4,10,3,8,COAT[0]); s.r(10,10,3,8,COAT[1])
    s.r(7,15,3,3,SHIRTD)
    s.r(2,11,2,6-R_,SHIRTD); s.r(13,11,2,6-L,'#d4c09a')
    s.r(2,17-R_,2,1,SKIN); s.r(13,17-L,2,1,SKIND)
    s.r(6,9,5,2,'#c0473a'); s.p(8,11,'#c0473a'); s.p(10,10,'#9b3329')
    s.r(5,4,7,6,SKIN); s.r(11,5,1,4,SKIND); s.r(6,9,5,1,SKIND)
    s.p(7,6,'#3b2620'); s.p(9,6,'#3b2620'); s.p(6,7,'#f2a08a'); s.p(10,7,'#f2a08a')
    s.r(5,4,1,3,'#6b3f27'); s.r(11,4,1,2,'#6b3f27')
    s.r(6,0,5,3,HAT); s.r(7,0,3,1,HATL); s.r(6,3,5,1,HATD)
    s.r(3,4,11,1,HAT); s.r(4,3,2,1,HAT); s.r(11,3,2,1,HAT)
    s.r(4,4,9,1,HATL); s.r(5,5,7,1,'#c58e66')
    s.line(5,10,11,15,'#5a3522')
    s.r(10,14,5,5,'#b78553'); s.r(10,14,5,2,'#9a6a3e'); s.p(12,16,'#e6c27a')
    outline(s); return s

def courier_up(f):
    s = C(16, 25); L, R_ = STEP[f]
    s.r(5,17,3,5-R_,PANTSD); s.r(9,17,3,5-L,PANTSD)
    s.r(4,21-R_,4,3,BOOT); s.r(9,21-L,4,3,BOOT)
    s.r(4,10,9,8,COAT[0]); s.r(10,10,3,8,COAT[1])
    s.r(2,11,2,6-L,SHIRTD); s.r(13,11,2,6-R_,'#d4c09a')
    s.r(2,17-L,2,1,SKIN); s.r(13,17-R_,2,1,SKIND)
    s.line(11,10,5,15,'#5a3522')                 # strap across the back
    s.r(2,14,4,5,'#b78553'); s.r(2,14,4,1,'#9a6a3e')
    s.r(5,4,7,6,'#6b3f27'); s.r(6,8,5,2,'#7d4a2e')  # hair
    s.r(6,9,5,1,SKIND)                               # neck
    s.r(6,0,5,3,HAT); s.r(7,0,3,1,HATL); s.r(6,3,5,1,HATD)
    s.r(3,4,11,1,HAT); s.r(4,3,2,1,HAT); s.r(11,3,2,1,HAT); s.r(4,4,9,1,HATD)
    outline(s); return s

def courier_side(f):
    """Facing right."""
    s = C(16, 25)
    stride = [(2, -2), (0, 0), (-2, 2), (0, 0)][f]
    lift = [0, 1, 0, 1][f]
    # back leg, then front leg
    s.r(6 + stride[1], 17, 3, 5, PANTSD); s.r(5 + stride[1], 21, 4, 3, BOOT)
    s.r(7 + stride[0], 17, 3, 5 - lift, PANTS); s.r(7 + stride[0], 21 - lift, 5, 3, BOOT)
    # bag on the back hip
    s.r(2, 13, 4, 6, '#b78553'); s.r(2, 13, 4, 2, '#9a6a3e'); s.p(3, 16, '#e6c27a')
    # torso
    s.r(5, 10, 7, 8, COAT[0]); s.r(10, 10, 2, 7, SHIRT); s.r(5, 10, 1, 8, COAT[1])
    s.line(6, 10, 9, 15, '#5a3522')
    # arm swinging (opposite the front leg)
    ax = [-1, 0, 1, 0][f]
    s.r(8 + ax, 11, 2, 6, SHIRTD); s.r(8 + ax, 17, 2, 1, SKIN)
    s.r(9, 9, 3, 2, '#c0473a')
    # head (profile)
    s.r(6, 4, 6, 6, SKIN); s.p(12, 6, SKIN); s.p(12, 7, SKIND)
    s.r(6, 4, 2, 4, '#6b3f27'); s.p(10, 6, '#3b2620'); s.p(10, 8, '#f2a08a')
    s.r(6, 9, 5, 1, SKIND)
    # hat
    s.r(6, 0, 6, 3, HAT); s.r(7, 0, 4, 1, HATL); s.r(6, 3, 6, 1, HATD)
    s.r(3, 4, 11, 1, HAT); s.r(4, 3, 9, 1, HAT); s.r(9, 4, 5, 1, HATL)
    outline(s); return s

# ---------------- horse with a rider ----------------
def rider_side(s, ox, oy, bob):
    """Rider sitting in the saddle of a left-facing horse sprite (drawn before flip)."""
    y = oy + bob
    s.r(ox+17, y+6, 4, 5, PANTS); s.r(ox+17, y+10, 3, 4, PANTS); s.r(ox+16, y+13, 4, 2, BOOT)
    s.r(ox+16, y-2, 7, 8, COAT[0]); s.r(ox+16, y-2, 2, 7, SHIRT); s.r(ox+22, y-2, 1, 8, COAT[1])
    s.r(ox+17, y+1, 2, 5, SHIRTD); s.r(ox+16, y+5, 2, 1, SKIN)      # arm holding reins
    s.r(ox+17, y-3, 3, 2, '#c0473a')
    s.r(ox+16, y-9, 6, 6, SKIN); s.p(ox+15, y-7, SKIN); s.p(ox+15, y-6, SKIND)
    s.r(ox+20, y-9, 2, 4, '#6b3f27'); s.p(ox+17, y-7, '#3b2620')
    s.r(ox+16, y-13, 6, 3, HAT); s.r(ox+17, y-13, 4, 1, HATL); s.r(ox+16, y-10, 6, 1, HATD)
    s.r(ox+13, y-9, 11, 1, HAT); s.r(ox+14, y-10, 9, 1, HAT)
    s.r(ox+22, y+1, 4, 5, '#b78553'); s.r(ox+22, y+1, 4, 1, '#9a6a3e')  # satchel behind

def horse_side_rider(f, coat, mane):
    h = horse(saddled=True, coat=coat, mane=mane, frame=f)
    s = C(40, 48)
    paste(s, h, 2, 15)
    lay = C(40, 48)
    rider_side(lay, 2, 17, [0, 1, 0, 1][f])
    outline(lay)
    paste(s, lay, 0, 0)
    return flip(s)    # face right

def horse_front(f, coat, mane, rider=True, back=False):
    """Toward the camera (down) or away from it (back=True). 32x48, hooves at bottom."""
    c0, c1, c2 = coat
    s = C(32, 48)
    lift = [(2, 0), (0, 0), (0, 2), (0, 0)][f]
    bob = [0, 1, 0, 1][f]
    # far legs (darker)
    s.r(11, 36, 3, 9 - lift[1], c1); s.r(18, 36, 3, 9 - lift[0], c1)
    s.r(11, 44 - lift[1], 3, 2, '#3f2c24'); s.r(18, 44 - lift[0], 3, 2, '#3f2c24')
    # body
    ell(s, 8, 24 + bob, 23, 40 + bob, c0)
    recolor_rows(s, 34, 42, c0, c1)
    # near legs
    s.r(9, 38, 3, 9 - lift[0], c0); s.r(20, 38, 3, 9 - lift[1], c0)
    s.r(9, 46 - lift[0], 3, 2, '#3f2c24'); s.r(20, 46 - lift[1], 3, 2, '#3f2c24')
    head = C(32, 48)
    if not back:
        s.r(9, 43 - lift[0], 3, 2, '#efe2c6')
        h = head
        h.r(13, 24 + bob, 6, 12, c0); h.r(13, 24 + bob, 2, 10, c2)
        ell(h, 12, 31 + bob, 19, 38 + bob, c1)
        h.p(14, 35 + bob, '#5a3423'); h.p(17, 35 + bob, '#5a3423')
        h.r(15, 25 + bob, 2, 8, '#e9dcc0')                         # blaze
        h.p(13, 27 + bob, '#2a1d18'); h.p(18, 27 + bob, '#2a1d18')
        h.r(12, 21 + bob, 2, 3, c0); h.r(18, 21 + bob, 2, 3, c0)     # ears
        h.r(14, 22 + bob, 4, 3, mane)
    else:
        s.r(14, 32 + bob, 4, 12, mane); s.r(15, 33 + bob, 2, 9, '#6b4836')   # tail
        s.r(13, 17 + bob, 6, 7, c0); s.r(12, 15 + bob, 2, 3, c0); s.r(18, 15 + bob, 2, 3, c0)
        s.r(14, 17 + bob, 4, 7, mane)
    # saddle blanket either side
    s.r(7, 27 + bob, 3, 6, '#a8473a'); s.r(22, 27 + bob, 3, 6, '#a8473a')
    lay = C(32, 48)
    if rider:
        y = bob
        # legs either side
        lay.r(6, 26 + y, 3, 7, PANTS); lay.r(23, 26 + y, 3, 7, PANTSD)
        lay.r(5, 32 + y, 4, 3, BOOT); lay.r(23, 32 + y, 4, 3, BOOT)
        lay.r(11, 15 + y, 10, 10, COAT[0]); lay.r(19, 15 + y, 2, 10, COAT[1])
        if not back:
            lay.r(14, 15 + y, 4, 10, SHIRT); lay.r(14, 14 + y, 4, 2, '#c0473a')
            lay.r(12, 8 + y, 8, 7, SKIN); lay.r(19, 9 + y, 1, 5, SKIND)
            lay.p(14, 11 + y, '#3b2620'); lay.p(17, 11 + y, '#3b2620')
            lay.r(9, 17 + y, 2, 6, SHIRTD); lay.r(21, 17 + y, 2, 6, SHIRTD)
            lay.r(10, 22 + y, 2, 1, SKIN); lay.r(20, 22 + y, 2, 1, SKIN)
        else:
            lay.r(12, 8 + y, 8, 7, '#6b3f27'); lay.r(13, 13 + y, 6, 2, SKIND)
            lay.r(9, 17 + y, 2, 6, SHIRTD); lay.r(21, 17 + y, 2, 6, SHIRTD)
            lay.r(17, 18 + y, 5, 6, '#b78553')
        lay.r(13, 3 + y, 6, 4, HAT); lay.r(14, 3 + y, 4, 1, HATL); lay.r(13, 6 + y, 6, 1, HATD)
        lay.r(9, 7 + y, 14, 1, HAT); lay.r(10, 6 + y, 12, 1, HAT)
        if not back: lay.r(11, 8 + y, 10, 1, '#c58e66')
    outline(s); outline(lay)
    paste(s, lay, 0, 0)
    if not back:
        outline(head); paste(s, head, 0, 0)
    return s

# ---------------- wagons (right-facing) ----------------
def harness_horse(f, coat=HORSE_COATS[0][0], mane=HORSE_COATS[0][1]):
    h = horse(saddled=False, coat=coat, mane=mane, frame=f)
    # collar + harness strap drawn onto the left-facing horse before flip
    d = C(h.w, h.h); d.im = h.im.copy(); d.d = ImageDraw.Draw(d.im)
    d.r(11, 6, 4, 9, '#5a3a26'); d.r(12, 7, 2, 7, '#7b5234'); d.p(12, 6, '#e6c27a')
    d.line(15, 11, 29, 11, '#4f3021'); d.line(15, 13, 29, 15, '#4f3021')
    return flip(d)

def wheel(s, cx, cy, r, f):
    import math
    ell(s, cx - r, cy - r, cx + r, cy + r, '#4a3328')
    ell(s, cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1, '#9a6a43')
    ell(s, cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2, '#00000000')
    for k in range(4):
        a = (k * math.pi / 4) + f * math.pi / 8
        x, y = round(math.cos(a) * (r - 1)), round(math.sin(a) * (r - 1))
        s.line(cx - x, cy - y, cx + x, cy + y, '#8a5a36')
    s.r(cx - 1, cy - 1, 2, 2, '#4a3328')

def cargo_wagon(f, loaded=False):
    s = C(46, 36)
    # bed
    s.r(4, 22, 32, 6, '#8a5a36'); s.r(4, 22, 32, 1, '#b8845a'); s.r(4, 25, 32, 1, '#6e4429')
    # canvas cover with hoops
    ell(s, 3, 4, 37, 30, '#efe3c4')
    s.r(3, 17, 35, 6, '#efe3c4')
    s.r(0, 22, 46, 14, '#00000000')
    s.r(4, 22, 32, 6, '#8a5a36'); s.r(4, 22, 32, 1, '#b8845a'); s.r(4, 25, 32, 1, '#6e4429')
    for x in (10, 20, 30): s.r(x, 6, 1, 16, '#d6c49c')
    recolor_rows(s, 6, 9, '#efe3c4', '#f8f0dc')
    s.r(5, 13, 31, 5, PAINT[0]); s.r(5, 17, 31, 1, PAINT[1])   # company band
    # seat + teamster at the front
    s.r(34, 18, 6, 3, '#6e4429')
    s.r(35, 10, 5, 8, COAT[0]); s.r(39, 10, 1, 8, COAT[1]); s.r(37, 12, 2, 4, SHIRTD)
    s.r(35, 5, 5, 5, SKIN); s.p(38, 7, '#3b2620'); s.r(35, 5, 2, 3, '#6b3f27')
    s.r(35, 1, 5, 3, HAT); s.r(33, 4, 9, 1, HAT); s.r(35, 3, 5, 1, HATD)
    s.line(40, 14, 45, 18, '#4f3021')                         # reins
    if loaded: s.r(0, 18, 5, 5, '#c4a274'); s.r(0, 18, 5, 1, '#d8bb8c')
    wheel(s, 10, 29, 6, f); wheel(s, 31, 30, 5, f)
    outline(s); return s

def stagecoach(f, lamps=False):
    s = C(48, 40)
    # body
    s.r(6, 12, 30, 16, PAINT[0]); s.r(6, 24, 30, 4, PAINT[1])
    s.r(5, 11, 32, 2, '#3a2c28'); s.r(4, 27, 34, 2, '#3a2c28')
    s.r(8, 9, 26, 2, '#4a3328')                               # roof rail
    s.r(10, 5, 14, 4, '#9a6a43'); s.r(10, 5, 14, 1, '#c99a62')  # luggage
    s.r(18, 5, 1, 4, '#6e4429')
    for wx in (9, 27): s.box(wx, 14, 7, 7, '#e6c27a'); s.r(wx+1, 15, 5, 5, '#5a5a6a'); s.r(wx+1, 15, 2, 2, '#9aa0b0')
    s.box(18, 13, 8, 14, '#e6c27a'); s.r(19, 14, 6, 12, PAINT[0]); s.r(20, 15, 4, 4, '#5a5a6a')
    s.r(6, 22, 30, 1, '#e6c27a')
    # driver's box
    s.r(36, 18, 7, 3, '#4a3328'); s.r(36, 21, 2, 6, '#4a3328')
    s.r(37, 10, 5, 8, COAT[0]); s.r(41, 10, 1, 8, COAT[1]); s.r(39, 12, 2, 4, SHIRTD)
    s.r(37, 5, 5, 5, SKIN); s.p(40, 7, '#3b2620'); s.r(37, 5, 2, 3, '#6b3f27')
    s.r(37, 1, 5, 3, HAT); s.r(35, 4, 9, 1, HAT); s.r(37, 3, 5, 1, HATD)
    s.line(42, 14, 47, 18, '#4f3021')
    if lamps:
        for lx in (3, 36): s.r(lx, 12, 3, 4, '#ffd98a'); s.r(lx, 11, 3, 1, '#3e3a40')
    wheel(s, 11, 32, 7, f); wheel(s, 31, 33, 6, f)
    outline(s); return s

def guard(f=0):
    """Escort with a rifle, facing the camera (12x20)."""
    s = C(12, 20)
    s.r(3, 13, 2, 5, PANTS); s.r(7, 13, 2, 5, PANTSD); s.r(2, 17, 3, 2, BOOT); s.r(7, 17, 3, 2, BOOT)
    s.r(2, 8, 8, 6, '#6a6a5a'); s.r(5, 8, 2, 6, '#e8d8b0')
    s.r(3, 3, 6, 5, SKIN); s.p(4, 5, '#3b2620'); s.p(7, 5, '#3b2620'); s.r(3, 6, 6, 1, '#7a5a40')
    s.r(1, 2, 10, 1, '#3a3430'); s.r(3, 0, 6, 2, '#3a3430')
    s.line(9, 4, 10, 15, '#4a3328'); s.p(9, 3, '#8a8a8a')
    outline(s); return s

if __name__ == '__main__':
    import os; os.makedirs(OUTDIR, exist_ok=True)
    sheet([[courier_down(f) for f in range(4)], [courier_up(f) for f in range(4)],
           [courier_side(f) for f in range(4)]], 16, 25, 'courier')
    rows = []
    for coat, mane in HORSE_COATS:
        rows.append([horse_side_rider(f, coat, mane) for f in range(4)]
                    + [boxed(horse_front(f, coat, mane), 40, 48, 4) for f in range(4)]
                    + [boxed(horse_front(f, coat, mane, back=True), 40, 48, 4) for f in range(4)])
    sheet(rows, 40, 48, 'rider')
    sheet([[boxed(harness_horse(f), 36, 33) for f in range(4)]], 36, 33, 'team_horse')
    sheet([[cargo_wagon(f) for f in range(4)], [cargo_wagon(f, True) for f in range(4)]], 46, 36, 'wagon')
    sheet([[stagecoach(f) for f in range(4)], [stagecoach(f, True) for f in range(4)]], 48, 40, 'coach')
    sheet([[guard()]], 12, 20, 'guard')
    print('sheets written to', OUTDIR)
