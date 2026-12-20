# Depot: trains, boats, ships, animals, camps, title backdrop. Original art drawn in code.
import sys, math; sys.path.insert(0, '/home/user/art')
from px import *
from game_sprites import sheet, flip, boxed, PAINT, COAT, horse, HORSE_COATS
OUTDIR = sys.argv[1] if len(sys.argv) > 1 else '/home/user/art/game'
import game_sprites; game_sprites.OUTDIR = OUTDIR

# ---------- train cars, seen from above, facing right (26x14) ----------
def car_base(roof, light, dark):
    s = C(26, 14)
    s.r(1, 1, 24, 12, roof); s.r(1, 1, 24, 2, light); s.r(1, 11, 24, 2, dark)
    return s
def engine_top():
    s = C(26, 14)
    s.r(2, 2, 22, 10, '#3a3a42'); s.r(2, 3, 22, 2, '#5d5d68'); s.r(2, 10, 22, 2, '#2a2a30')
    for x in (12, 17): s.r(x, 2, 1, 10, '#c9a24b')
    ell(s, 14, 4, 18, 9, '#c9a24b'); s.p(15, 5, '#f0d488')          # dome
    ell(s, 19, 4, 23, 9, '#1e1e22'); ell(s, 20, 5, 22, 8, '#3a3a42')   # stack
    s.r(1, 1, 9, 12, '#8a2a22'); s.r(1, 1, 9, 2, '#b04034'); s.r(1, 11, 9, 2, '#6a1e18')  # cab roof
    poly(s, [(24, 2), (25, 7), (24, 11)], '#b8402a')                  # cowcatcher
    outline(s); return s
def tender_top():
    s = car_base('#2a2a30', '#44444c', '#1e1e22')
    s.r(3, 3, 20, 8, '#1a1a1e')
    for (x, y) in [(5,4),(8,6),(12,5),(15,7),(19,4),(10,8),(17,9),(6,8)]: s.p(x, y, '#5a5a64')
    outline(s); return s
def mail_top():
    s = car_base(PAINT[0], PAINT[0], PAINT[1])
    s.r(1, 6, 24, 2, PAINT[1])
    s.box(9, 4, 8, 6, '#efe4c4'); s.r(10, 6, 6, 1, '#a33a2a')
    outline(s); return s
def freight_top():
    s = car_base('#8a5a36', '#a8784a', '#6e4429')
    for x in range(3, 24, 4): s.r(x, 1, 1, 12, '#6e4429')
    s.r(1, 6, 24, 2, '#c99a62')
    outline(s); return s
def coach_top():
    s = car_base('#3a5a4a', '#4f7563', '#2a4236')
    for x in (6, 13, 20): s.r(x, 6, 2, 2, '#8a9a90')
    outline(s); return s

# ---------- steamboat (side, facing right) 52x40, waterline at row 33 ----------
def steamboat(f, lit=False):
    s = C(52, 40)
    win = '#ffd27a' if lit else '#5a6a7a'
    # hull
    poly(s, [(8, 26), (48, 26), (44, 33), (8, 33)], '#efe4c4')
    s.r(8, 30, 38, 3, '#c8bca0'); s.r(8, 26, 40, 1, PAINT[0])
    # main deck with posts
    s.r(9, 18, 36, 8, '#f4ead2'); s.r(9, 18, 36, 1, '#d8ccb0')
    for x in range(11, 44, 5): s.r(x, 19, 1, 7, '#c8bca0')
    for x in range(13, 42, 5): s.r(x, 21, 2, 2, win)
    # texas deck + pilot house
    s.r(14, 12, 24, 6, '#e8dcc0'); s.r(14, 12, 24, 1, PAINT[0]); s.r(14, 16, 24, 1, PAINT[1])
    for x in range(16, 36, 5): s.r(x, 14, 2, 1, win)
    s.box(30, 6, 8, 7, '#f4ead2'); s.r(32, 8, 4, 2, win); s.r(29, 5, 10, 2, PAINT[0])
    # twin stacks with crowns
    for x in (22, 26):
        s.r(x, 0, 2, 12, '#2a2a2a'); s.r(x - 1, 0, 4, 1, '#c9a24b')
    # stern paddle wheel (housing + turning paddles)
    s.box(1, 17, 9, 16, '#8a3a2a')
    for k in range(4):
        y = 18 + ((k * 4 + f) % 14)
        s.r(2, y, 7, 1, '#3a1a12')
    s.r(1, 16, 9, 2, '#6a2a1e')
    outline(s); return s

def ship():
    s = C(70, 50)
    poly(s, [(4, 38), (66, 38), (58, 47), (10, 47)], '#3a2a22')
    s.r(8, 38, 54, 2, '#c9a24b')
    s.r(14, 34, 38, 4, '#e8dcc0')
    for mx in (16, 34, 52):
        s.r(mx, 4, 2, 30, '#5a4030')
        for (yy, ww) in ((6, 14), (16, 18), (26, 16)):
            s.box(mx - ww // 2 + 1, yy, ww, 8, '#f4efe0'); s.r(mx - ww // 2 + 2, yy + 1, ww - 2, 1, '#ffffff')
            s.r(mx - ww // 2 + 2, yy + 6, ww - 2, 1, '#d8d0bc')
    s.box(40, 22, 5, 12, '#2a2a2a'); s.r(40, 22, 5, 2, '#a33a2a')
    s.line(4, 38, 0, 28, '#5a4030')
    outline(s); return s

# ---------- animals (side, facing right, 2 walk frames) ----------
def wolf(f):
    s = C(16, 11)
    c, d, l = '#7d7872', '#5e5a56', '#a29d96'
    legs = [(3, 0), (0, 1)][f]
    s.r(3 + legs[0], 6, 2, 4, d); s.r(10 - legs[0], 6, 2, 4, d)
    s.r(5 - legs[1], 6, 2, 4, c); s.r(12 + legs[1], 6, 1, 4, c)
    s.r(3, 3, 10, 4, c); s.r(3, 3, 10, 1, l); s.r(4, 6, 8, 1, d)
    s.r(11, 1, 4, 4, c); s.r(14, 3, 2, 2, c); s.p(15, 3, '#2a2420')   # head + snout
    s.r(11, 0, 1, 2, d); s.r(13, 0, 1, 2, d); s.p(13, 2, '#f0d070')   # ears, eye
    s.line(3, 3, 0, 6, d); s.p(0, 7, l)                                # tail
    outline(s); return s
def bear(f):
    s = C(22, 15)
    c, d, l = '#6a4428', '#4e301c', '#86593a'
    st = [(0, 1), (1, 0)][f]
    s.r(3 + st[0], 9, 3, 5, d); s.r(14 + st[1], 9, 3, 5, d)
    s.r(5 - st[0], 9, 3, 5, c); s.r(16 - st[1], 9, 3, 5, c)
    ell(s, 2, 2, 19, 12, c); s.r(4, 3, 12, 2, l); recolor_rows(s, 9, 12, c, d)
    ell(s, 15, 3, 21, 9, c); s.r(19, 6, 2, 2, '#c09070'); s.p(21, 6, '#2a2420')
    s.r(16, 2, 2, 2, d); s.p(18, 5, '#2a2420')
    outline(s); return s
def buffalo(f):
    s = C(20, 14)
    c, d, wool = '#4a3424', '#34241a', '#6e4e34'
    st = [(0, 1), (1, 0)][f]
    s.r(4 + st[0], 9, 2, 4, d); s.r(13 + st[1], 9, 2, 4, d)
    s.r(6 - st[0], 9, 2, 4, c); s.r(15 - st[1], 9, 2, 4, c)
    ell(s, 2, 4, 15, 11, c)
    ell(s, 9, 1, 18, 11, wool); s.r(11, 2, 5, 2, '#8a6a4a')           # shaggy hump/shoulders
    ell(s, 15, 5, 19, 11, d); s.p(18, 9, '#1e1410')                    # head
    s.p(16, 4, '#e8dcc0'); s.p(17, 3, '#e8dcc0')                       # horn
    s.line(2, 6, 0, 9, d)
    outline(s); return s

# ---------- camps ----------
def tent(dark=False):
    s = C(24, 18)
    can, can_d, can_l = ('#d8cba4', '#b8a880', '#ece2c4') if not dark else ('#5a4436', '#3e2e24', '#74584a')
    poly(s, [(1, 16), (11, 1), (22, 16)], can)
    poly(s, [(11, 1), (22, 16), (15, 16)], can_d)
    s.line(11, 1, 5, 12, can_l)
    poly(s, [(9, 16), (12, 7), (15, 16)], '#3a2a22')                   # opening
    s.r(10, 0, 2, 2, '#6e4429')
    s.r(0, 16, 24, 1, '#8a6a44')                                         # pegs line
    outline(s); return s
def campfire(f):
    s = C(12, 12)
    s.r(1, 9, 10, 2, '#6e4429'); s.r(3, 8, 6, 2, '#8a5a36'); s.p(2, 9, '#c99a62')
    for (x, y) in [(1, 10), (10, 10), (0, 9), (11, 9)]: s.p(x, y, '#8a8278')   # stones
    flame = [[(5, 3, 2, 6), (3, 5, 2, 4), (7, 4, 2, 5)], [(5, 2, 2, 7), (3, 4, 2, 5), (7, 5, 2, 4)],
             [(5, 4, 2, 5), (3, 5, 2, 4), (7, 3, 2, 6)]][f]
    for (x, y, w, h) in flame: s.r(x, y, w, h, '#f0a030')
    s.r(5, 6, 2, 3, '#ffe08a'); s.p(flame[0][0], flame[0][1], '#ffd27a')
    outline(s); return s
def resting_horse():
    h = horse(saddled=True)
    return flip(h)

# ---------- title backdrop (320x180) and train (side, facing right) ----------
def title_bg():
    W, H = 320, 180
    c = C(W, H, seed=9); R = c.R
    bands = ['#2a2148', '#3e2c5a', '#5e3660', '#8a4458', '#b5584a', '#d8744a', '#ec9a52', '#f6c46a']
    sky_h = 112
    bh = sky_h / len(bands)
    for i, col in enumerate(bands):
        y0 = int(i * bh); c.r(0, y0, W, int(bh) + 1, col)
        if i + 1 < len(bands):   # dithered band edge
            for x in range(0, W, 2): c.p(x + (int(i) % 2), int((i + 1) * bh) - 1, bands[i + 1])
    for _ in range(40):
        x, y = R.randrange(W), R.randrange(int(sky_h * 0.4)); c.p(x, y, '#fff6df')
    ell(c, 58, 90, 98, 130, '#ffd98a'); ell(c, 62, 94, 94, 126, '#ffe9b0')
    for y in (100, 105, 109): c.r(56, y, 44, 1, '#f0b060')            # sun stripes
    def mesa(cx, w, h, col, top):
        poly(c, [(cx - w // 2 - 10, sky_h), (cx - w // 2, sky_h - h), (cx + w // 2, sky_h - h), (cx + w // 2 + 10, sky_h)], col)
        c.r(cx - w // 2, sky_h - h, w, 2, top)
    mesa(150, 90, 30, '#7a3f48', '#9a5458'); mesa(280, 60, 20, '#7a3f48', '#9a5458'); mesa(205, 40, 46, '#6a3442', '#8a4a52')
    c.r(0, sky_h, W, H - sky_h, '#9a6238'); c.r(0, sky_h, W, 3, '#b47a46')
    for _ in range(260):
        x, y = R.randrange(W), R.randrange(sky_h + 4, H)
        c.r(x, y, R.choice((1, 2, 3)), 1, R.choice(['#7e4e2c', '#b07444', '#8a5632']))
    # rails: ties then rails
    ry = 142
    for x in range(0, W, 6): c.r(x, ry + 1, 4, 4, '#5c3a22'); c.p(x, ry + 1, '#7a5034')
    c.r(0, ry, W, 1, '#c8c0b0'); c.r(0, ry + 1, W, 1, '#6a6258')
    # telegraph poles
    prev = None
    for x in range(14, W + 60, 64):
        c.r(x, ry - 58, 2, 60, '#3a2414'); c.r(x - 5, ry - 56, 12, 1, '#3a2414')
        if prev:
            for k in range(prev, x):
                t = (k - prev) / (x - prev)
                c.p(k, ry - 55 + int(math.sin(t * math.pi) * 5), '#2a1810')
        prev = x
    # cacti and a little town on the horizon
    for (x, y) in [(30, 160), (290, 166)]:
        from px import cactus
        paste(c, cactus(), x, y - 22)
    for (x, w, h) in [(232, 12, 8), (246, 9, 11), (257, 14, 7), (273, 8, 9)]:
        c.r(x, sky_h - h, w, h, '#5a2e3a'); c.p(x + 2, sky_h - h + 3, '#f6c46a')
    return c
def title_train():
    s = C(170, 34)
    dark, red, brass = '#2e2e34', '#8a2a22', '#c9a24b'
    # two coaches + tender + engine
    for i in range(2):
        x = 2 + i * 44
        s.box(x, 6, 40, 20, '#3a5a4a'); s.r(x + 1, 7, 38, 2, '#4f7563'); s.r(x - 1, 4, 42, 3, '#2a4236')
        for k in range(4): s.r(x + 4 + k * 9, 11, 6, 6, '#f6c46a'); s.r(x + 4 + k * 9, 11, 6, 2, '#ffe6a8')
        s.r(x + 1, 22, 38, 2, '#2a4236')
        for wx in (x + 8, x + 30): ell(s, wx - 3, 24, wx + 3, 30, '#1e1e22'); s.p(wx, 27, brass)
    s.box(92, 12, 20, 14, '#2a2a30'); s.r(93, 10, 18, 3, '#1a1a1e')
    for wx in (97, 107): ell(s, wx - 3, 24, wx + 3, 30, '#1e1e22')
    # engine
    s.box(114, 2, 18, 24, red); s.r(116, 5, 10, 8, '#f6c46a'); s.r(113, 0, 20, 3, '#5a1a14')
    s.box(130, 10, 30, 14, dark); s.r(131, 11, 28, 2, '#5d5d68')
    for x in (138, 146): s.r(x, 10, 1, 14, brass)
    s.box(150, 0, 6, 11, dark); s.r(148, 0, 10, 2, brass)
    ell(s, 140, 6, 145, 11, brass)
    poly(s, [(158, 18), (168, 30), (158, 30)], '#b8402a')
    s.r(158, 12, 3, 4, '#ffe08a')
    for wx in (124, 138, 152): ell(s, wx - 5, 22, wx + 5, 32, '#1e1e22'); ell(s, wx - 3, 24, wx + 3, 30, red); s.p(wx, 27, brass)
    s.line(124, 27, 152, 27, '#8a8a90')
    outline(s); return s

if __name__ == '__main__':
    sheet([[engine_top(), tender_top(), mail_top(), freight_top(), coach_top()]], 26, 14, 'train')
    sheet([[steamboat(f) for f in range(4)], [steamboat(f, True) for f in range(4)]], 52, 40, 'steamboat')
    sheet([[ship()]], 70, 50, 'ship')
    sheet([[wolf(f) for f in range(2)]], 16, 11, 'wolf')
    sheet([[bear(f) for f in range(2)]], 22, 15, 'bear')
    sheet([[buffalo(f) for f in range(2)]], 20, 14, 'buffalo')
    sheet([[tent(), tent(True)]], 24, 18, 'tent')
    sheet([[campfire(f) for f in range(3)]], 12, 12, 'campfire')
    sheet([[boxed(resting_horse(), 36, 33)]], 36, 33, 'camp_horse')
    title_bg().im.save(f'{OUTDIR}/title_bg.png')
    title_train().im.save(f'{OUTDIR}/title_train.png')
    print('ok')
