#!/usr/bin/env python3
"""Build the hand-lettered title plate and tiny geometric tables for AFTERGLOW.

The art is drawn on the Apple II dot grid. A cell gets exactly one delay bit,
so even the highlights have to share a palette with their six neighbours.
There are no rendered animation frames in the binary.
"""
import math
import random
import sys
from collections import defaultdict, deque

W, H = 280, 192
K, V, G, B, O, F = range(6)  # black, violet, green, blue, orange, white
rng = random.Random(6502)
canvas = [bytearray(W) for _ in range(H)]


def dot(x, y, color):
    if 0 <= x < W and 0 <= y < H:
        canvas[y][x] = color


def rule(x0, x1, y, color):
    for x in range(x0, x1):
        dot(x, y, color)


def emit(name, data):
    print(name + ':')
    for i in range(0, len(data), 16):
        print('    .byte ' + ','.join('$%02x' % (d & 255) for d in data[i:i+16]))


def sky():
    for _ in range(156):
        x, y = rng.randrange(W), rng.randrange(114)
        if 20 < y < 64 and 8 < x < 272:
            continue
        dot(x, y, rng.choice([V, B, B, F]))
    for x, y in [(24, 11), (59, 74), (245, 66), (208, 83), (263, 19), (91, 7)]:
        for d in range(-2, 3):
            dot(x, y+d, F if abs(d) < 2 else B)
            dot(x+d, y, F if abs(d) < 2 else B)
    # A striped solar disc. The narrow uncovered lines widen at the horizon.
    for y in range(64, 132):
        r = int(1.09*math.sqrt(max(0, 37**2-(y-101)**2)))
        col = F if y < 73 else O if y < 97 else V
        if y in (75, 82, 88, 93, 94, 99, 100, 105, 106, 107, 112, 113, 114, 118, 119, 120):
            col = K
        rule(140-r, 140+r, y, col)
    for y in range(78, 128):
        if y % 3 != 0 or y in (96, 99, 114):
            continue
        half = 36 + (y-78)*2
        start = max(0, 140-half)
        for x in range(start, 280-start, 4):
            if abs(x-140) > 41 and rng.random() < .6:
                dot(x, y, V if y < 105 else O)


def terrain(points, bottom, lit, shaded):
    line = []
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        for x in range(x0, x1):
            line.append(round(y0+(y1-y0)*(x-x0)/(x1-x0)) + rng.choice([-1,0,0,0,1]))
    for x, y in enumerate(line):
        slope = line[min(W-1,x+4)]-line[max(0,x-4)]
        for j in range(y, bottom):
            d = j-y
            color = K
            if d == 0:
                color = lit
            elif slope > 0 and d < 3+slope*2:
                color = lit if (x+j*2)%6 < 3 and d < 6 else shaded if j%2 == 0 else K
            elif d < 7 and (j & 1) == 0:
                color = shaded
            dot(x, j, color)


def island():
    terrain([(0,103),(14,87),(26,93),(51,79),(74,100),(84,95),(109,115),
             (125,109),(140,117),(152,114),(164,116),(184,102),(195,107),
             (218,88),(228,94),(249,75),(268,95),(280,86)], 134, V, B)
    terrain([(0,96),(15,106),(36,102),(61,118),(83,109),(116,129),
             (145,125),(171,130),(207,110),(224,118),(244,101),(280,97)], 134, B, V)
    # A small radio observatory on the ridge. Two lights flash in the demo.
    for x, y in [(42, 88), (232, 96)]:
        for j in range(y, 122):
            rule(x-1, x+2, j, K)
            dot(x, j, F if (j-y) % 5 < 2 else B)
            if j > y+8:
                for side in (-1, 1):
                    dot(x+side*((j-y-8)//4), j, B)
        dot(x, y-2, O)
    for x in list(range(0,78,4))+list(range(204,280,4)):
        top = 111+rng.randrange(16)
        for y in range(top, 133):
            half = (y-top) // 5
            rule(x-half, x+half+1, y, K)
    for y in [131, 133, 135]:
        rule(0, W, y, B if y != 133 else V)
        rule(102, 178, y, O)
    for y in range(136, 192):
        w = int((194-y)*.68) + 4
        for _ in range(8):
            x = rng.randrange(0, W)
            n = rng.randrange(2, 13)
            rule(x, x+n, y, rng.choice([V, B, B]))
        for _ in range(3):
            x = rng.randrange(140-w, 140+w)
            n = rng.randrange(3, w+4)
            rule(x-n//2, x+n//2, y, rng.choice([V, O, O, O, F if y < 173 else V]))
        if y % 4 == 1:
            rule(121+(y-136)//4, 159-(y-136)//4, y, F if y < 154 else O)


# A custom italic display face. Outer contours come first, then counters.
GLYPH = {
    'A': [[(0,34),(0,7),(7,0),(23,0),(23,34),(16,34),(16,23),(7,23),(7,34)],
          [(7,17),(7,10),(10,7),(16,7),(16,17)]],
    'F': [[(0,34),(0,0),(22,0),(22,7),(7,7),(7,14),(19,14),(19,21),(7,21),(7,34)]],
    'T': [[(0,0),(23,0),(23,7),(15,7),(15,34),(8,34),(8,7),(0,7)]],
    'E': [[(0,0),(22,0),(22,7),(7,7),(7,14),(19,14),(19,20),(7,20),(7,27),(22,27),(22,34),(0,34)]],
    'R': [[(0,34),(0,0),(18,0),(23,5),(23,16),(18,21),(24,34),(16,34),(10,22),(7,22),(7,34)],
          [(7,7),(15,7),(16,8),(16,14),(15,15),(7,15)]],
    'G': [[(6,0),(24,0),(24,7),(9,7),(7,9),(7,25),(9,27),(17,27),(17,21),(13,21),(13,15),(24,15),(24,34),(6,34),(0,28),(0,6)]],
    'L': [[(0,0),(7,0),(7,27),(21,27),(21,34),(0,34)]],
    'O': [[(6,0),(18,0),(24,6),(24,28),(18,34),(6,34),(0,28),(0,6)],
          [(9,7),(15,7),(17,9),(17,25),(15,27),(9,27),(7,25),(7,9)]],
    'W': [[(0,0),(7,0),(7,26),(12,26),(12,9),(19,9),(19,26),(24,26),(24,0),(31,0),(31,28),(25,34),(6,34),(0,28)]],
}


def wordmark():
    widths = [max(x for x,y in GLYPH[c][0]) for c in 'AFTERGLOW']
    base = (W-sum(widths)-8*4-9)//2
    shape = set()
    for ch, w in zip('AFTERGLOW', widths):
        for y in range(34):
            xs = []
            for poly in GLYPH[ch]:
                for (x0,y0),(x1,y1) in zip(poly, poly[1:]+poly[:1]):
                    if min(y0,y1) <= y < max(y0,y1):
                        xs.append(round(x0+(y+.5-y0)*(x1-x0)/(y1-y0)))
            xs.sort()
            for a,b in zip(xs[::2],xs[1::2]):
                for x in range(a,b):
                    shape.add((x+base+(33-y)//4,y+23))
        base += w+4
    for x,y in shape:
        dot(x-2, y+3, V)
        dot(x-1, y+2, V)
    for x,y in shape:
        t = y-23
        color = F if t < 11 or t == 33 else B if t < 17 else K if t==17 else V if t < 25 else O
        if (x-1,y) not in shape or (x+1,y) not in shape or (x,y-1) not in shape:
            color = F
        dot(x,y,color)
    # The ][ badge and its ruled wings.
    for y in range(7,16):
        for x in (136,142):
            rule(x, x+2, y, F)
        if y in (7,15):
            rule(131,138,y,F)
            rule(142,149,y,F)
    for off, ink in [(0, B), (3, V), (6, O)]:
        rule(73+off*3,123,8+off,ink)
        rule(157,207-off*3,8+off,ink)


def scanline(row):
    for i in range(0, W, 7):
        cell = row[i:i+7]
        phase = sum(c in (B,O) for c in cell) > sum(c in (G,V) for c in cell)
        bits = 128 if phase else 0
        for k, c in enumerate(cell):
            if c == F or (c != K and ((i+k) & 1) == (c in (G,O))):
                bits |= 1 << k
        yield bits


def pack(src):
    """Literal runs of 1..127 or 3..130 bytes copied from an earlier offset."""
    out, literals = bytearray(), bytearray()
    positions = defaultdict(lambda: deque(maxlen=48))

    def flush():
        if literals:
            out.append(len(literals))
            out.extend(literals)
            literals.clear()

    i = 0
    while i < len(src):
        size = 0
        for pos in reversed(positions[src[i:i+3]]):
            length = 0
            while length < 130 and i+length < len(src) and src[pos+length] == src[i+length]:
                length += 1
            if length > size:
                size, link = length, pos
            if size >= 130:
                break
        if size >= 4:
            flush()
            out.extend([0x80 | (size-3), link & 255, 0x40+(link >> 8)])
        else:
            literals.append(src[i])
            if len(literals) == 127:
                flush()
            size = 1
        for pos in range(i, i+size):
            positions[src[pos:pos+3]].append(pos)
        i += size
    flush()
    out.append(0)
    return out


def main():
    sky()
    island()
    wordmark()
    plate = pack(bytes(v for row in canvas for v in scanline(row)))
    print('Title plate:', len(plate), 'bytes', file=sys.stderr)
    emit('plate', plate)
    emit('row40lo', [y*40 for y in range(192)])
    emit('row40hi', [0x40+(y*40 >> 8) for y in range(192)])
    # Quarter of a polar texture-address field. The 6502 reflects this
    # into four quadrants, with a different winding in each one.
    radii, angles = [], []
    for y in range(28):
        for x in range(24):
            dx, dy = (x+.5)*1.55, y+.5
            radius = math.hypot(dx, dy)
            radii.append(round(1520/(radius+1.7)))
            depth = 192 if radius < 4.3 else 128 if radius < 10.5 else 0
            angles.append(round(math.atan2(dy, dx)*64/math.pi) | depth)
    emit('radii', radii)
    emit('angles', angles)
    emit('star_x', [rng.randrange(8)+rng.choice([0,32]) for _ in range(64)])
    emit('star_y', [rng.randrange(3,144) for _ in range(64)])
    emit('star_ink', [rng.choice([1,4,8,12,16,32,64,129,136,144]) for _ in range(64)])


if __name__ == '__main__':
    main()
