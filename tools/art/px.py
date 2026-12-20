# Shared pixel helpers for Depot test art
from PIL import Image, ImageDraw
import random

def hx(s, a=255):
    if isinstance(s, tuple): return s
    s = s.lstrip('#')
    if len(s) == 8: a = int(s[6:8], 16)
    return (int(s[0:2],16), int(s[2:4],16), int(s[4:6],16), a)

OUT = '#4a2e25'   # warm dark outline, never black

class C:
    def __init__(s, w, h, seed=3):
        s.w, s.h = w, h
        s.im = Image.new('RGBA', (w, h), (0,0,0,0))
        s.d = ImageDraw.Draw(s.im)
        s.R = random.Random(seed)
    def r(s, x, y, w, h, c):
        if w > 0 and h > 0: s.d.rectangle([x, y, x+w-1, y+h-1], fill=hx(c))
    def p(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h: s.im.putpixel((x, y), hx(c))
    def line(s, x0, y0, x1, y1, c):
        s.d.line([x0, y0, x1, y1], fill=hx(c))
    def box(s, x, y, w, h, fill, out=OUT):
        s.r(x, y, w, h, out); s.r(x+1, y+1, w-2, h-2, fill)
    def tint(s, x, y, w, h, col, a):
        """Blend a translucent rectangle (shadows / light)."""
        if w <= 0 or h <= 0: return
        lay = Image.new('RGBA', (s.w, s.h), (0,0,0,0))
        ImageDraw.Draw(lay).rectangle([x, y, x+w-1, y+h-1], fill=hx(col, a))
        s.im.alpha_composite(lay)
    def ellipse_tint(s, x, y, w, h, col, a):
        lay = Image.new('RGBA', (s.w, s.h), (0,0,0,0))
        ImageDraw.Draw(lay).ellipse([x, y, x+w-1, y+h-1], fill=hx(col, a))
        s.im.alpha_composite(lay)
    def sprite(s, x, y, rows, leg, flip=False):
        for j, row in enumerate(rows):
            if flip: row = row[::-1]
            for i, ch in enumerate(row):
                if ch in leg: s.p(x+i, y+j, leg[ch])
    def save(s, path, scale):
        s.im.resize((s.w*scale, s.h*scale), Image.NEAREST).save(path)

# --- tiny pixel font (3x5, a few wider glyphs) ---
F = {
 'A':["010","101","111","101","101"], 'B':["110","101","110","101","110"],
 'C':["011","100","100","100","011"], 'D':["110","101","101","101","110"],
 'E':["111","100","110","100","111"], 'F':["111","100","110","100","100"],
 'G':["011","100","101","101","011"], 'H':["101","101","111","101","101"],
 'I':["111","010","010","010","111"], 'K':["101","110","100","110","101"],
 'L':["100","100","100","100","111"], 'M':["10001","11011","10101","10001","10001"],
 'N':["1001","1101","1011","1001","1001"], 'O':["010","101","101","101","010"],
 'P':["110","101","110","100","100"], 'R':["110","101","110","101","101"],
 'S':["011","100","010","001","110"], 'T':["111","010","010","010","010"],
 'U':["101","101","101","101","111"], 'W':["10001","10001","10101","11011","10001"],
 'Y':["101","101","010","010","010"], 'X':["101","101","010","101","101"],
 '$':["011","110","010","011","110"], '0':["111","101","101","101","111"],
 '1':["010","110","010","010","111"], '2':["110","001","010","100","111"],
 '5':["111","100","110","001","110"], '8':["111","101","111","101","111"],
 '7':["111","001","010","010","010"], '.':["0","0","0","0","1"], ' ':["00","00","00","00","00"],
 '&':["010","101","010","101","011"],
}
def text_w(t): return sum(len(F[ch][0])+1 for ch in t) - 1
def text(c, x, y, t, col):
    for ch in t:
        g = F[ch]
        for j, row in enumerate(g):
            for i, v in enumerate(row):
                if v == '1': c.p(x+i, y+j, col)
        x += len(g[0]) + 1

import numpy as np
def outline(c, col=OUT):
    a = np.array(c.im)
    op = a[:,:,3] > 0
    nb = np.zeros_like(op)
    nb[1:,:] |= op[:-1,:]; nb[:-1,:] |= op[1:,:]; nb[:,1:] |= op[:,:-1]; nb[:,:-1] |= op[:,1:]
    edge = nb & ~op
    a[edge] = hx(col)
    c.im = Image.fromarray(a); c.d = ImageDraw.Draw(c.im)

def recolor_rows(c, y0, y1, src, dst):
    """Shade: replace colour src by dst in rows y0..y1 (simple form shading)."""
    a = np.array(c.im); s = np.array(hx(src)); d = np.array(hx(dst))
    band = a[y0:y1]
    m = np.all(band == s, axis=2)
    band[m] = d
    c.im = Image.fromarray(a); c.d = ImageDraw.Draw(c.im)

def paste(dst, spr, x, y):
    dst.im.alpha_composite(spr.im, (x, y))

def poly(c, pts, col):
    c.d.polygon(pts, fill=hx(col))
def ell(c, x0, y0, x1, y1, col):
    c.d.ellipse([x0, y0, x1, y1], fill=hx(col))

# ---------------- sprites ----------------
TROT = [  # (dx, lift) for pair A (near front + far back) and pair B (far front + near back)
    ((-3, 2), (2, 0)), ((0, 0), (0, 3)), ((2, 0), (-3, 2)), ((0, 3), (0, 0))]

def _leg(s, x, ytop, dx, lift, col, sock=False):
    yb = 29 - lift
    n = yb - ytop
    for k in range(n + 1):
        xx = x + round(dx * k / max(1, n))
        s.r(xx, ytop + k, 3, 1, col)
    hx_ = x + dx
    if sock: s.r(hx_, yb-3, 3, 2, '#efe2c6')
    s.r(hx_, yb-1, 3, 2, '#3f2c24')

def horse(saddled=True, coat=('#b0693a','#8c4f2b','#c98650'), mane='#4a3226', frame=None, tail=0):
    s = C(36, 33)
    if frame is None: A, B = (0, 0), (0, 0)
    else: A, B = TROT[frame % 4]
    c0, c1, c2 = coat
    # tail (behind body)
    t = tail
    poly(s, [(28,9),(31,9),(33+t,14),(33+t,22),(31+t,24),(29,17)], mane)
    s.line(31,11,32+t,19,'#664634')
    # far legs (darker)
    _leg(s, 14, 18, B[0], B[1], c1); _leg(s, 22, 17, A[0], A[1], c1)
    # body + thigh + chest
    ell(s, 9, 8, 29, 20, c0)
    ell(s, 20, 8, 30, 20, c0)
    poly(s, [(7,4),(11,1),(16,8),(15,15),(10,15)], c0)       # neck
    poly(s, [(2,7),(5,3),(8,2),(10,5),(8,9),(5,13),(2,13)], c0)  # head
    ell(s, 1, 9, 5, 14, c1)                                     # muzzle
    poly(s, [(7,0),(9,0),(9,3),(7,3)], c0)                       # ear
    # near legs
    _leg(s, 10, 18, A[0], A[1], c0, sock=True); _leg(s, 27, 17, B[0], B[1], c0)
    # form shading: underside darker, back lighter
    recolor_rows(s, 16, 21, c0, c1)
    recolor_rows(s, 21, 28, c1, c1)
    recolor_rows(s, 8, 11, c0, c2)
    # mane along neck
    poly(s, [(7,1),(10,0),(16,7),(16,9),(13,8)], mane)
    s.line(9,1,14,7,'#6b4836')
    # face
    s.p(5,6,'#2a1d18'); s.p(6,6,'#2a1d18'); s.p(5,5,'#fff3dc')
    s.p(2,11,'#5a3423')
    s.line(5,4,4,9,'#e9dcc0')                                    # blaze
    if saddled:
        poly(s, [(15,9),(24,9),(24,14),(15,14)], '#a8473a')      # blanket
        s.line(15,14,24,14,'#7d3129'); s.line(15,9,24,9,'#c9644f')
        s.r(16,12,8,1,'#e6c27a')                                  # trim
        ell(s, 16, 6, 23, 11, '#6e4429')                          # saddle
        s.r(17,7,5,2,'#8f5c37')
        s.r(15,4,2,3,'#6e4429'); s.p(15,4,'#8f5c37')              # horn
        s.line(19,11,19,17,'#4f3021'); s.r(18,17,3,2,'#c9b38a')  # stirrup
        # bedroll
        s.r(23,6,3,4,'#9aa078'); s.p(24,7,'#b5ba90')
    # bridle + rein
    s.line(4,4,8,8,'#4f3021'); s.p(3,10,'#c9b38a')
    outline(s)
    return s

def courier(bag=True, vest='#8a5a36', shirt='#efe0bf', hat='#7a4b2e', frame=None):
    s = C(16, 25)
    L = R_ = 0
    if frame is not None: L, R_ = [(1, 0), (0, 0), (0, 1), (0, 0)][frame % 4]
    hatd, hatl = '#5a3522', '#9a6640'
    if hat != '#7a4b2e': hatd, hatl = '#38343a', '#6a646c'
    skin, skind = '#efbf92', '#d29a73'
    # legs + boots
    s.r(5,17,3,5-L,'#5e5a6e'); s.r(9,17,3,5-R_,'#4d4a5c')
    s.r(4,21-L,4,3,'#4a3328'); s.r(9,21-R_,4,3,'#4a3328')
    # torso: cream shirt, brown vest
    s.r(4,10,9,8,shirt)
    s.r(4,10,3,8,vest); s.r(10,10,3,8,vest)
    s.r(12,10,1,8,'#00000033')
    s.r(7,15,3,3,'#e2cfa8')
    # arms
    s.r(2,11,2,6-R_,'#e2cfa8'); s.r(13,11,2,6-L,'#d4c09a')
    s.r(2,17-R_,2,1,skin); s.r(13,17-L,2,1,skind)
    # neckerchief
    s.r(6,9,5,2,'#c0473a'); s.p(8,11,'#c0473a'); s.p(10,10,'#9b3329')
    # head
    s.r(5,4,7,6,skin); s.r(11,5,1,4,skind); s.r(6,9,5,1,skind)
    s.p(7,6,'#3b2620'); s.p(9,6,'#3b2620')
    s.p(6,7,'#f2a08a'); s.p(10,7,'#f2a08a')
    s.r(5,4,1,3,'#6b3f27'); s.r(11,4,1,2,'#6b3f27')   # hair at sides
    # hat
    s.r(6,0,5,3,hat); s.r(7,0,3,1,hatl)
    s.r(6,3,5,1,hatd)
    s.r(3,4,11,1,hat); s.r(4,3,2,1,hat); s.r(11,3,2,1,hat)
    s.r(4,4,9,1,hatl); s.r(5,5,7,1,'#c58e66')        # brim shadow on face
    if bag:
        s.line(5,10,11,15,'#5a3522')                   # strap
        s.r(10,14,5,5,'#b78553'); s.r(10,14,5,2,'#9a6a3e')
        s.p(12,16,'#e6c27a')                            # buckle
        s.r(11,13,3,1,'#fbf4e2'); s.p(12,12,'#fbf4e2')  # letter peeking out
    outline(s)
    return s

def barrel():
    s = C(12, 14)
    s.r(1,1,10,12,'#9c6a3f'); s.r(1,1,2,12,'#b88250'); s.r(9,1,2,12,'#7d5130')
    ell(s, 1, 0, 10, 4, '#8a5c37'); ell(s, 2, 1, 9, 3, '#6e4729')
    for y in (4, 10): s.r(1,y,10,1,'#6b6a6e'); s.p(2,y,'#a3a2a6')
    outline(s); return s

def crate(w=12, h=12):
    s = C(w+2, h+2); s.im2 = None
    _c = C(w, h); s0 = s; s = _c
    s.r(0,0,w,4,'#d0a36b'); s.r(0,4,w,h-4,'#b4844f')
    s.r(0,3,w,1,'#a4743f')
    s.line(0,4,w-1,h-1,'#9a6a3c'); s.r(0,4,1,h-4,'#c99a62'); s.r(w-1,4,1,h-4,'#8e6035')
    s.r(1,1,w-2,1,'#e0b884')
    paste(s0, s, 1, 1); outline(s0); return s0

def sack():
    s = C(11, 12)
    ell(s, 0, 3, 10, 11, '#d6c39a'); s.r(4,1,3,3,'#c4ae84')
    s.p(4,0,'#c4ae84'); s.p(6,0,'#c4ae84')
    ell(s, 5, 5, 10, 11, '#c1ac83')
    s.r(3,6,4,3,'#a3483b'); s.p(4,7,'#d6c39a')            # stamped mark
    s.r(3,3,5,1,'#8a6a45')
    outline(s); return s

def cactus():
    s = C(14, 22)
    g, gd, gl = '#6f8f4e', '#56723d', '#8fae62'
    s.r(5,0,5,22,g); s.r(5,0,1,22,gl); s.r(9,0,1,22,gd)
    s.r(1,6,3,8,g); s.r(1,12,5,3,g); s.r(1,6,1,8,gl)
    s.r(11,4,3,7,g); s.r(9,9,5,3,g); s.r(13,4,1,7,gd)
    s.r(6,0,3,1,gl)
    for (x,y) in [(7,3),(7,8),(7,13),(7,18),(2,9),(12,6)]: s.p(x,y,'#e8e2b8')
    s.p(7,0,'#e88aa0'); s.p(12,3,'#f0c060')                 # flowers
    outline(s); return s

def lamp():
    s = C(8, 30)
    s.r(3,7,2,22,'#3e3a40'); s.r(3,7,1,22,'#5d5860')
    s.r(1,28,6,2,'#3e3a40')
    s.r(1,2,6,6,'#3e3a40'); s.r(2,3,4,4,'#ffd98a'); s.r(2,3,2,2,'#fff2c4')
    s.r(2,0,4,2,'#3e3a40')
    outline(s); return s

# 4x5 sign font (clearer at small sizes)
F4 = {
 'A':["0110","1001","1111","1001","1001"], 'B':["1110","1001","1110","1001","1110"],
 'C':["0111","1000","1000","1000","0111"], 'D':["1110","1001","1001","1001","1110"],
 'E':["1111","1000","1110","1000","1111"], 'F':["1111","1000","1110","1000","1000"],
 'G':["0111","1000","1011","1001","0111"], 'I':["111","010","010","010","111"],
 'L':["1000","1000","1000","1000","1111"], 'M':["10001","11011","10101","10001","10001"],
 'N':["1001","1101","1011","1001","1001"], 'O':["0110","1001","1001","1001","0110"],
 'P':["1110","1001","1110","1000","1000"], 'R':["1110","1001","1110","1010","1001"],
 'S':["0111","1000","0110","0001","1110"], 'T':["11111","00100","00100","00100","00100"],
 'U':["1001","1001","1001","1001","0110"], 'W':["10001","10001","10101","11011","10001"],
 'Y':["10001","01010","00100","00100","00100"], 'K':["1001","1010","1100","1010","1001"],
 'H':["1001","1001","1111","1001","1001"], 'X':["1001","1001","0110","1001","1001"],
 ' ':["00","00","00","00","00"], '$':["0111","1010","0110","0101","1110"],
 '5':["1111","1000","1110","0001","1110"], '0':["0110","1001","1001","1001","0110"],
 '1':["010","110","010","010","111"], '2':["1110","0001","0110","1000","1111"],
}
def text4_w(t): return sum(len(F4[ch][0])+1 for ch in t) - 1
def text4(c, x, y, t, col):
    for ch in t:
        g = F4[ch]
        for j, row in enumerate(g):
            for i, v in enumerate(row):
                if v == '1': c.p(x+i, y+j, col)
        x += len(g[0]) + 1
