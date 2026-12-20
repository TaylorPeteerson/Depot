# Depot building interiors (128x128 portraits). Original art drawn in code.
import sys; sys.path.insert(0, '/home/user/art')
from px import *
OUTDIR = sys.argv[1] if len(sys.argv) > 1 else '/home/user/art/game/interiors'
S = 128
WB = 50   # wall bottom

def clerk(vest='#4f5f6e', shirt='#f1e6d0', hat=None, visor=False):
    cl = courier(bag=False, vest=vest, shirt=shirt, hat='#4f4a52')
    if hat is None:
        cl.r(0, 0, 16, 6, '#00000000'); cl.r(4, 6, 1, 4, '#00000000'); cl.r(12, 6, 1, 4, '#00000000')
        cl.r(5, 3, 7, 3, '#5a3522'); cl.r(4, 4, 9, 2, '#5a3522')
        if visor: cl.r(4, 4, 9, 1, '#5f9a6e'); cl.r(3, 5, 11, 1, '#4c8058')
        cl.r(5, 6, 7, 3, '#efbf92'); cl.p(7, 7, '#3b2620'); cl.p(9, 7, '#3b2620')
        outline(cl)
    return cl

def room(paper, accent, floor=('#b07a4c', '#c48b59', '#946039'), wains='#8a5a36', seed=5):
    c = C(S, S, seed=seed); R = c.R
    c.r(0, 0, S, S, '#2a1c18')
    FL, FLL, FLD = floor
    c.r(3, WB, S - 6, S - WB - 2, FL)
    for i, y in enumerate(range(WB, S - 2, 6)):
        c.r(3, y, S - 6, 1, FLD); c.r(3, y + 1, S - 6, 1, FLL)
        off = (i * 23) % 40
        for x in range(3 + off, S - 3, 40): c.r(x, y, 1, 6, FLD)
    c.r(3, 3, S - 6, WB - 3, paper)
    for x in range(5, S - 3, 8):
        c.r(x, 5, 1, 26, accent)
        for y in range(9, 30, 8): c.p(x + 4, y, accent)
    c.r(3, 3, S - 6, 2, '#4f3428')
    c.r(3, 31, S - 6, 2, '#d8c49a'); c.r(3, 33, S - 6, 1, '#8e6c4e')
    c.r(3, 34, S - 6, WB - 34, wains)
    for x in range(5, S - 5, 12): c.box(x, 36, 10, 10, wains); c.r(x + 1, 37, 8, 1, '#a8784a')
    c.r(3, WB - 2, S - 6, 2, '#5a3a26')
    c.r(1, 3, 2, S - 5, '#5d4033'); c.r(S - 3, 3, 2, S - 5, '#5d4033')
    return c

def finish(c, name):
    c.tint(0, 0, S, S, '#ffb070', 14)
    for i in range(6):
        a = 10
        c.tint(0, S - 2 - i * 2, S, 2 + i * 2, '#1e1410', a); c.tint(0, 0, 2 + i * 2, S, '#1e1410', a)
        c.tint(S - 2 - i * 2, 0, 2 + i * 2, S, '#1e1410', a)
    c.r(0, S - 2, S, 2, '#2a1c18')
    c.im.save(f'{OUTDIR}/{name}.png')

def put(c, spr, x, y):
    c.ellipse_tint(x + 1, y + spr.h - 4, spr.w - 2, 5, '#2a1c18', 80); paste(c, spr, x, y)

def counter(c, x, y, w, top='#c9925a', front='#8a5a36'):
    c.box(x, y, w, 6, top); c.r(x + 1, y + 1, w - 2, 2, '#ddaa72' if top == '#c9925a' else top)
    c.box(x + 1, y + 5, w - 2, 14, front)
    for xx in range(x + 4, x + w - 12, 14): c.box(xx, y + 8, 10, 8, front); c.r(xx + 1, y + 9, 8, 1, '#a8784a')
    c.tint(x, y + 19, w, 3, '#2a1c18', 80)

def window(c, x, y, w=22, h=20, view='hills'):
    c.box(x, y, w, h, '#e9dcbc')
    c.r(x + 2, y + 2, w - 4, h - 4, '#bcd9e0'); c.r(x + 2, y + 2, w - 4, 5, '#e2f0f0')
    c.r(x + 2, y + h - 8, w - 4, 6, '#c9b680'); c.r(x + 2, y + h - 5, w - 4, 3, '#b19a62')
    c.r(x + w // 2, y + 2, 1, h - 4, '#e9dcbc'); c.r(x + 2, y + h // 2, w - 4, 1, '#e9dcbc')
    for cx in (x - 3, x + w - 2): c.box(cx, y - 2, 5, h + 3, '#a3463a'); c.r(cx + 2, y - 1, 1, h + 1, '#c0604c')
    c.box(x - 4, y - 4, w + 8, 3, '#5a3a26')

def lamp(c, x, y=0, length=20):
    c.r(x, y, 1, length, '#3e3a40'); c.box(x - 5, y + length, 11, 4, '#3e3a40'); c.r(x - 3, y + length + 4, 7, 3, '#ffd98a')
    c.ellipse_tint(x - 40, y + length + 10, 80, 46, '#ffc070', 30)

def rug(c, x, y, w, h, col='#a84a3a'):
    c.box(x, y, w, h, '#8a3a34'); c.r(x + 3, y + 3, w - 6, h - 6, col); c.r(x + 6, y + 6, w - 12, h - 12, '#c0604c')
    for xx in range(x + 8, x + w - 8, 6): c.r(xx, y + h // 2, 3, 1, '#e6c27a')

def shelves(c, x, y, w, h, items):
    c.box(x, y, w, h, '#6e4429')
    R = c.R
    for sy in range(y + 2, y + h - 2, 8):
        c.r(x + 1, sy + 6, w - 2, 1, '#9a6a43')
        xx = x + 2
        while xx < x + w - 5:
            iw = R.choice((2, 3, 4)); ih = R.choice((3, 4, 5))
            c.r(xx, sy + 6 - ih, iw, ih, R.choice(items)); c.p(xx, sy + 6 - ih, '#fff6dc')
            xx += iw + 1

# ---------------- rooms ----------------
def post_office():
    c = room('#6f8a74', '#e0d2a8')
    window(c, 8, 6)
    px0 = 44
    c.box(px0 - 2, 4, 58, 30, '#6e4429')
    for j in range(4):
        for i in range(7):
            x, y = px0 + i * 8, 6 + j * 7
            c.r(x, y, 7, 6, '#3a2620')
            if c.R.random() < 0.75:
                c.r(x + 1, y + 2, 5, 3, c.R.choice(['#f6eedb', '#efe0bf', '#e8d0a0', '#d9e2ec']))
                if c.R.random() < 0.3: c.p(x + 4, y + 2, '#c0473a')
    c.box(108, 8, 10, 10, '#6e4429'); ell(c, 109, 9, 116, 16, '#f6eedb'); c.p(112, 12, OUT); c.p(112, 11, OUT)
    put(c, clerk(visor=True), 56, 44)
    counter(c, 20, 60, 88)
    c.box(64, 40, 3, 20, '#c9a24b'); c.box(84, 40, 3, 20, '#c9a24b'); c.box(64, 38, 23, 3, '#c9a24b')
    c.box(26, 52, 12, 8, '#c4a274'); c.r(31, 52, 2, 8, '#8a5a36')
    c.box(92, 55, 10, 5, '#f6eedb'); c.r(95, 56, 3, 1, '#c0473a')
    lamp(c, 76)
    rug(c, 34, 96, 60, 18)
    put(c, sack(), 100, 100); put(c, sack(), 108, 108); put(c, crate(), 8, 100)
    finish(c, 'post_office')

def general_store():
    c = room('#8a6a4a', '#a8885e')
    items = ['#c9694a', '#e7c66d', '#7da26b', '#6f8fb0', '#d8c49a', '#a85a8a', '#efe0bf']
    shelves(c, 6, 4, 54, 44, items); shelves(c, 68, 4, 54, 44, items)
    put(c, clerk(vest='#7a3d31'), 56, 46)
    counter(c, 14, 62, 100)
    c.box(22, 54, 9, 9, '#e7c66d'); c.r(23, 55, 7, 2, '#f0d488')          # cheese wheel / jar
    for i in range(3): c.box(40 + i * 5, 56, 4, 7, '#c9e0e0'); c.r(41 + i * 5, 58, 2, 4, ['#c9694a', '#e7c66d', '#7da26b'][i])
    c.box(88, 54, 14, 9, '#8e8a84'); c.box(93, 50, 4, 4, '#c9a24b')          # cash register
    c.r(90, 56, 10, 2, '#c9a24b')
    lamp(c, 64)
    put(c, barrel(), 6, 98); put(c, barrel(), 18, 104)
    for k in range(3): put(c, sack(), 92 + k * 9, 100 + (k % 2) * 6)
    put(c, crate(14, 12), 50, 104)
    finish(c, 'general_store')

def stable():
    c = room('#7a5a3a', '#8a6a48', floor=('#b89a5a', '#cdb06c', '#9a7e46'), wains='#6e4429')
    for i in range(3):
        x = 6 + i * 42
        c.box(x, 10, 38, 46, '#6e4429'); c.r(x + 2, 12, 34, 30, '#4a3022')
        c.r(x + 1, 42, 36, 2, '#9a6a43')
        for xx in range(x + 2, x + 36, 5): c.r(xx, 44, 2, 12, '#8a5a36')
    from game_sprites import HORSE_COATS
    for i, (coat, mane) in enumerate(HORSE_COATS):
        h = horse(saddled=False, coat=coat, mane=mane)
        paste(c, h, 7 + i * 42, 14)
    for i in range(3):
        c.box(8 + i * 42, 46, 34, 10, '#8a5a36')                            # stall gates over the horses' legs
        for xx in range(10 + i * 42, 40 + i * 42, 5): c.r(xx, 47, 2, 8, '#a8784a')
    # hay and tack
    for (x, y) in [(10, 92), (24, 98), (100, 90)]:
        c.box(x, y, 18, 12, '#d8b968'); c.r(x + 1, y + 3, 16, 1, '#b8994a'); c.r(x + 1, y + 7, 16, 1, '#b8994a')
    c.box(54, 96, 22, 8, '#7d5232'); c.r(56, 97, 18, 3, '#6fa0b0')       # trough
    put(c, barrel(), 112, 108)
    c.r(84, 70, 1, 18, '#6e4429'); c.box(80, 86, 10, 4, '#6e4429')        # pitchfork
    finish(c, 'stable')

def bank():
    c = room('#5f6f6a', '#c9b48a', floor=('#8a5a44', '#a06a50', '#6e4434'), wains='#5a3a2a')
    c.box(84, 6, 36, 42, '#6a6a72'); ell(c, 88, 10, 116, 44, '#8a8a94'); ell(c, 92, 14, 112, 40, '#6a6a72')
    ell(c, 98, 21, 106, 33, '#c9a24b'); c.r(101, 22, 2, 10, '#8e6f2e')    # vault door wheel
    window(c, 10, 6, 26, 20)
    c.box(44, 8, 30, 20, '#c9a24b'); c.r(46, 10, 26, 16, '#7a6a52'); c.r(50, 14, 18, 8, '#9a8a70')  # portrait
    put(c, clerk(vest='#2f3a4a', shirt='#f6eedb'), 56, 44)
    counter(c, 16, 62, 96, top='#6e4434', front='#5a3a2a')
    for x in range(36, 100, 4): c.r(x, 44, 1, 18, '#c9a24b')
    c.r(34, 42, 68, 3, '#c9a24b')
    paste(c, clerk(vest='#2f3a4a', shirt='#f6eedb'), 57, 44)
    c.box(20, 54, 12, 8, '#c9a24b')
    for i in range(4): c.r(22, 55 + i * 2, 8, 1, '#f0d488')                  # coin stacks
    c.box(90, 56, 14, 6, '#5a7a5a'); c.r(92, 57, 10, 3, '#8aa08a')         # banknotes
    lamp(c, 64)
    rug(c, 30, 98, 68, 20, col='#3a5a6a')
    finish(c, 'bank')

def blacksmith():
    c = room('#5a4a42', '#6a5a50', floor=('#7a6a5a', '#8a7a68', '#6a5a4a'), wains='#4a3a32')
    c.box(10, 8, 40, 46, '#6a5a50')
    for y in range(10, 52, 4): c.r(11, y, 38, 1, '#5a4a42')
    c.box(14, 30, 32, 22, '#3a3030'); ell(c, 18, 34, 42, 50, '#e8823a'); ell(c, 22, 38, 38, 48, '#ffd27a')
    c.r(26, 4, 8, 8, '#3a3030')
    c.ellipse_tint(0, 20, 70, 60, '#ff9040', 50)
    for i in range(6): c.r(60 + i * 9, 10, 2, 14, '#3e3a40'); c.r(58 + i * 9, 24, 6, 3, '#6a6a72')   # tools on wall
    c.box(56, 70, 26, 8, '#3e3a40'); c.box(64, 78, 10, 14, '#3e3a40'); c.r(56, 70, 26, 2, '#7a7680')   # anvil
    c.box(60, 90, 18, 6, '#6e4429')
    put(c, clerk(vest='#6e4429', shirt='#d8c49a'), 88, 70)
    c.box(96, 100, 20, 10, '#7d5232'); c.r(98, 101, 16, 4, '#5a7a8a')   # quench tub
    for (x, y) in [(14, 100), (28, 106)]:
        c.box(x, y, 12, 4, '#6a6a72'); c.r(x + 1, y + 1, 10, 1, '#9a9aa2')    # horseshoes stack
    finish(c, 'blacksmith')

def sheriff():
    c = room('#8a7a5a', '#a8946a')
    # cell with bars
    c.box(76, 6, 46, 54, '#4a3a32'); c.r(78, 8, 42, 50, '#3a2c26')
    c.box(82, 36, 34, 8, '#6e4429')                                        # cot
    for x in range(78, 122, 5): c.r(x, 6, 2, 56, '#6a6a72'); c.p(x, 6, '#9a9aa2')
    c.r(76, 30, 46, 2, '#6a6a72')
    c.box(10, 8, 16, 20, '#e8d6a8'); c.r(12, 10, 12, 2, '#6b2f27'); ell(c, 13, 13, 22, 22, '#b08a64')   # wanted
    c.box(30, 8, 16, 20, '#e8d6a8'); c.r(32, 10, 12, 2, '#6b2f27'); ell(c, 33, 13, 42, 22, '#a07a54')
    c.box(52, 10, 18, 4, '#6e4429')
    for i in range(3): c.r(54 + i * 6, 14, 2, 12, '#4a3328')                 # rifle rack
    c.box(14, 62, 50, 8, '#8a5a36'); c.r(15, 63, 48, 2, '#a8784a'); c.box(16, 70, 4, 14, '#6e4429'); c.box(58, 70, 4, 14, '#6e4429')
    put(c, clerk(vest='#6e4429', shirt='#d8c49a', hat=True), 32, 44)
    c.box(42, 58, 4, 4, '#e6c27a')                                          # star on the desk
    c.box(22, 58, 12, 5, '#f6eedb')
    lamp(c, 40)
    put(c, barrel(), 104, 100)
    c.box(8, 104, 18, 10, '#c99a62')
    finish(c, 'sheriff')

def doctor():
    c = room('#cfc6ae', '#e8dfc8', floor=('#b89a76', '#c8aa86', '#9a7e5e'), wains='#8a7a62')
    window(c, 10, 6)
    c.box(46, 6, 28, 40, '#8a5a36')
    for y in range(10, 44, 8):
        c.r(47, y + 6, 26, 1, '#a8784a')
        for x in range(49, 71, 4): c.r(x, y + 2, 2, 4, c.R.choice(['#6fa0b0', '#a3483b', '#7da26b', '#e7c66d', '#d8d0c0']))
    c.box(82, 38, 38, 16, '#efe8d8'); c.r(84, 39, 34, 4, '#ffffff'); c.box(82, 50, 38, 6, '#8a7a62')   # bed
    c.box(84, 30, 10, 8, '#ffffff')
    c.box(84, 56, 3, 10, '#6e4429'); c.box(115, 56, 3, 10, '#6e4429')
    put(c, clerk(vest='#2a2a30', shirt='#f6eedb'), 56, 60)
    c.box(70, 76, 12, 8, '#3a2a22'); c.r(72, 74, 8, 2, '#3a2a22'); c.p(76, 79, '#c9a24b')   # doctor's bag
    c.box(20, 84, 10, 10, '#efe8d8'); c.r(24, 85, 2, 8, '#c03030'); c.r(21, 88, 8, 2, '#c03030')
    rug(c, 36, 100, 56, 16, col='#6a7a5a')
    finish(c, 'doctor')

def telegraph():
    c = room('#6a7a8a', '#c9d0d8')
    window(c, 90, 6)
    c.box(8, 8, 60, 22, '#2a2a30')                                          # wire map board
    for (a, b) in [((12, 24), (30, 12)), ((30, 12), (50, 20)), ((50, 20), (64, 12)), ((30, 12), (40, 26))]:
        c.line(a[0], a[1], b[0], b[1], '#c9a24b')
    for p in [(12, 24), (30, 12), (50, 20), (64, 12), (40, 26)]: c.r(p[0] - 1, p[1] - 1, 3, 3, '#f6eedb')
    c.box(16, 62, 96, 8, '#8a5a36'); c.r(17, 63, 94, 2, '#a8784a'); c.box(18, 70, 4, 16, '#6e4429'); c.box(106, 70, 4, 16, '#6e4429')
    put(c, clerk(visor=True), 48, 44)
    c.box(66, 56, 12, 6, '#3e3a40'); c.r(68, 54, 8, 2, '#c9a24b'); c.r(76, 52, 2, 4, '#3e3a40')   # telegraph key
    c.box(84, 54, 10, 8, '#6e4429'); c.r(86, 55, 6, 4, '#c9a24b')         # sounder
    for i in range(3): c.box(24 + i * 6, 58, 5, 4, '#f6eedb')
    c.r(66, 0, 1, 56, '#2a2a30'); c.r(90, 0, 1, 52, '#2a2a30')             # wires down the wall
    lamp(c, 40)
    put(c, crate(), 100, 100)
    finish(c, 'telegraph')

def depot():
    c = room('#7a6a52', '#a89070')
    c.box(8, 6, 44, 40, '#5a3a22'); c.box(14, 14, 32, 22, '#2a2018'); c.r(15, 15, 30, 20, '#d8c890')
    c.r(29, 15, 1, 20, '#2a2018')
    put(c, clerk(visor=True), 22, 18)
    c.box(8, 40, 44, 6, '#8a5a36')
    c.box(60, 6, 30, 30, '#2a2a2a')
    for y in range(10, 34, 4): c.r(63, y, 24, 1, '#e8dcb8'); c.r(80, y, 5, 1, '#f0c060')
    c.box(70, 0, 10, 6, '#efe4c4')
    c.box(96, 8, 26, 22, '#3b2a1e'); c.r(98, 10, 22, 18, '#9cc4d8')        # window with a train
    c.r(98, 20, 22, 6, '#2e2e34'); c.r(110, 16, 4, 6, '#8a2a22'); c.r(100, 26, 20, 2, '#5a5a62')
    c.box(40, 78, 54, 6, '#a8784a'); c.box(40, 70, 54, 5, '#8a5a36')
    c.box(42, 84, 3, 10, '#6e4429'); c.box(89, 84, 3, 10, '#6e4429')
    put(c, courier(), 60, 62)
    put(c, sack(), 102, 96); put(c, sack(), 110, 104); put(c, crate(), 10, 100); put(c, crate(10, 9), 12, 90)
    finish(c, 'depot')

def landing():
    c = room('#8a7458', '#a08a6a', floor=('#9a7a54', '#ae8c62', '#7e6244'), wains='#6e5236')
    c.box(10, 4, 86, 46, '#3b2a1e')
    c.r(12, 6, 82, 26, '#9cc4d8'); c.r(12, 32, 82, 16, '#4f7d9a')
    for y in (36, 41, 45): c.r(18, y, 10, 1, '#8ab4c8'); c.r(56, y, 8, 1, '#8ab4c8')
    sys.path.insert(0, '/home/user/art')
    from extra_sprites import steamboat
    b = steamboat(0)
    import numpy as np
    a = np.array(b.im)
    for k, v in (((255, 0, 255), (168, 71, 58)), ((192, 0, 192), (125, 49, 41))):
        m = np.all(a[:, :, :3] == k, axis=2); a[m, :3] = v
    b.im = Image.fromarray(a); paste(c, b, 28, 8)
    c.r(10, 48, 86, 4, '#6b4a2b')
    for i in range(3): c.box(100, 70 + i * 0, 1, 1, '#000000')
    for (x, y) in [(102, 54), (110, 62), (100, 70)]:
        c.box(x, y, 16, 10, '#efe4c4'); c.r(x + 1, y + 3, 14, 1, '#c8bca0'); c.r(x + 1, y + 6, 14, 1, '#c8bca0')
    for i in range(4): c.box(12, 92 + i * 4, 30, 4, '#8a5a36'); c.r(13, 93 + i * 4, 3, 2, '#d8b080')
    put(c, clerk(vest='#5a6a4a', shirt='#e9d6d0', hat=True), 60, 70)
    put(c, barrel(), 104, 104); put(c, crate(), 82, 104)
    finish(c, 'landing')

def hotel():
    c = room('#8a3a3a', '#c0604c', floor=('#9a6a44', '#ae7c52', '#7e5434'), wains='#5a2e2a')
    c.box(80, 6, 40, 28, '#6e4429')
    for j in range(3):
        for i in range(5):
            c.r(83 + i * 7, 9 + j * 8, 5, 6, '#3a2620'); c.r(85 + i * 7, 10 + j * 8, 1, 3, '#c9a24b')   # key hooks
    # stairs on the left
    for k in range(8):
        c.box(6, 10 + k * 6, 34 - k * 3, 6, '#8a5a36'); c.r(7, 11 + k * 6, 32 - k * 3, 1, '#a8784a')
    c.r(38, 8, 2, 52, '#6e4429')
    put(c, clerk(vest='#2a2a30', shirt='#f6eedb'), 92, 34)
    counter(c, 70, 52, 54)
    c.box(76, 46, 6, 6, '#c9a24b'); c.p(78, 45, '#c9a24b')                   # bell
    c.box(96, 48, 14, 4, '#f6eedb')
    lamp(c, 60)
    c.box(14, 86, 26, 12, '#7a2e3a'); c.r(16, 84, 22, 4, '#8a3a4a')           # sofa
    c.box(46, 100, 6, 10, '#b8603e'); ell(c, 42, 88, 56, 102, '#6f8f4e')
    rug(c, 60, 92, 56, 22, col='#7a2e3a')
    finish(c, 'hotel')

def saloon():
    c = room('#6a3a2e', '#a8604a', floor=('#8a5a36', '#9a6a44', '#6e4429'), wains='#4a2a22')
    c.box(8, 6, 112, 30, '#4a2e22')
    for sy in (10, 20):
        c.r(9, sy + 8, 110, 1, '#8a5a36')
        for x in range(12, 116, 4): c.r(x, sy + 2, 2, 6, c.R.choice(['#6a8a5a', '#a3483b', '#c9a24b', '#5a6a8a', '#e8dcc0']))
    c.box(48, 8, 32, 10, '#c9a24b'); c.r(50, 10, 28, 6, '#9cc4d8')            # mirror
    put(c, clerk(vest='#2a2a30', shirt='#f6eedb'), 60, 40)
    c.r(66, 46, 6, 1, '#6a4a32')
    counter(c, 6, 56, 116, top='#a8784a', front='#6e4429')
    c.r(6, 74, 116, 2, '#c9a24b')                                           # brass foot rail
    for x in (24, 40, 92): c.box(x, 50, 4, 6, '#c9e0e0'); c.r(x + 1, 52, 2, 3, '#e8b050')   # glasses
    # piano and a table with cards
    c.box(8, 88, 34, 22, '#3a2420'); c.r(10, 98, 30, 3, '#f6eedb')
    for x in range(10, 40, 3): c.r(x, 98, 1, 2, '#2a2020')
    c.box(70, 94, 34, 12, '#8a5a36'); c.r(71, 95, 32, 2, '#a8784a')
    c.box(80, 96, 4, 3, '#f6eedb'); c.box(88, 97, 4, 3, '#f6eedb'); c.p(94, 96, '#c9a24b')
    lamp(c, 64, 0, 12)
    finish(c, 'saloon')

def generic():
    c = room('#8a7a5a', '#a8946a')
    window(c, 12, 6); window(c, 92, 6)
    c.box(48, 8, 30, 22, '#c9a24b'); c.r(50, 10, 26, 18, '#7a8a6a'); c.r(50, 22, 26, 6, '#6a5a3a')
    c.box(40, 70, 48, 12, '#8a5a36'); c.r(41, 71, 46, 2, '#a8784a'); c.box(42, 82, 3, 12, '#6e4429'); c.box(83, 82, 3, 12, '#6e4429')
    for x in (30, 92): c.box(x, 72, 8, 6, '#a8784a'); c.box(x + 1, 66, 6, 6, '#8a5a36')
    c.box(56, 66, 6, 5, '#f6eedb'); c.box(66, 64, 4, 7, '#6fa0b0')
    put(c, barrel(), 8, 100)
    c.box(14, 36, 12, 14, '#3e3a40'); c.r(18, 0, 4, 36, '#3e3a40'); c.r(16, 44, 8, 4, '#e8823a')   # stove
    lamp(c, 64)
    rug(c, 30, 100, 68, 18)
    finish(c, 'generic')

if __name__ == '__main__':
    import os; os.makedirs(OUTDIR, exist_ok=True)
    for f in (post_office, general_store, stable, bank, blacksmith, sheriff, doctor, telegraph, depot, landing, hotel, saloon, generic):
        f()
    print('ok')
