#!/usr/bin/env python3
"""Build the foil cross-section and text strip for the final movement."""
import math
from art import B, F, K, O, V, emit, scanline

# Seven scanlines per glyph, five bits per line. Four hardware dots per bit.
glyphs = {
    ' ': [0]*7, '!': [4,4,4,4,4,0,4],
    '0': [14,17,19,21,25,17,14], '1': [4,12,4,4,4,4,14],
    '2': [14,17,1,6,8,16,31], '4': [2,6,10,18,31,2,2],
    '5': [31,16,30,1,1,17,14], '6': [6,8,16,30,17,17,14],
    '8': [14,17,17,14,17,17,14],
    'A': [14,17,17,31,17,17,17], 'B': [30,17,17,30,17,17,30],
    'D': [30,17,17,17,17,17,30], 'E': [31,16,16,30,16,16,31],
    'F': [31,16,16,30,16,16,16], 'G': [14,17,16,23,17,17,14],
    'H': [17,17,17,31,17,17,17], 'I': [14,4,4,4,4,4,14],
    'K': [17,18,20,24,20,18,17], 'L': [16,16,16,16,16,16,31],
    'M': [17,27,21,21,17,17,17], 'N': [17,25,25,21,19,19,17],
    'O': [14,17,17,17,17,17,14], 'R': [30,17,17,30,20,18,17],
    'S': [15,16,16,14,1,1,30], 'T': [31,4,4,4,4,4,4],
    'W': [17,17,17,21,21,27,17], 'Z': [31,1,2,4,8,16,31],
}


def marquee():
    message = 'HELLO DENNISON!   6502   1 MHZ   48K   ONE BIT   AFTERGLOW'
    print('.align 256')
    for row in range(7):
        dots = [0] * 280
        for ch in message:
            for mask in [16, 8, 4, 2, 1, 0]:
                dots.extend([int(bool(glyphs[ch][row] & mask))]*4)
        assert len(dots) <= 256*7
        dots.extend([0]*(256*7-len(dots)))
        emit('letters%d' % row, [sum(v << i for i, v in enumerate(dots[x:x+7]))
                                 for x in range(0, len(dots), 7)])


def foil(angle):
    """One cross-section of a square beam, with ruled edges on each face."""
    row = bytearray(280)
    corners = [angle*math.pi/64+i*math.pi/2 for i in range(5)]
    xs = [round(139.5+92*math.sin(t)) for t in corners]
    for i, dye in enumerate([B, V, O, V]):
        a, b = xs[i], xs[i+1]
        if a >= b:
            continue
        width = b-a
        for x in range(a,b):
            p = 128*(x-a)//width
            v = dye
            if min(p,127-p) <= 2:
                v = F
            elif min(p,127-p) < 7 or 101 <= p < 104:
                v = K
            elif 10 <= p <= 12 or 108 <= p <= 114:
                v = F if width > 60 else K
            elif width < 65:
                if (x-a) % 4 < 2:
                    v = K
            elif 14 < p < 94:
                gloss = 22+round(52*math.cos(corners[i]+math.pi/4))
                if abs(p-gloss) <= 5:
                    v = F
                elif p < 27 and (x-a) % 4 < 2:
                    v = K
            row[x] = v
    return list(scanline(row))[6:34]


def main():
    marquee()
    # Transposing this small 1D texture lets the 6502 select any orientation
    # with X and stream the row straight into two Apple video scanlines.
    states = [foil(n) for n in range(128)]
    for n, column in enumerate(zip(*states)):
        emit('foil%d' % n, column)


if __name__ == '__main__':
    main()
