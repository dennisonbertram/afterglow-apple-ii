#!/usr/bin/env python3
"""An original two-part score. One event every two video frames."""
import math

# Eight bars per section at most. Each cell is a sixteenth note.
# MIDI pitches for arpeggios in D minor. Rests leave the other oscillator solo.
chords = {
    'd': (38, [50, 57, 62, 65, 69, 72, 76, 77]),
    'b': (34, [46, 53, 58, 62, 65, 69, 72, 74]),
    'f': (41, [48, 53, 60, 65, 69, 72, 76, 77]),
    'c': (36, [48, 55, 60, 64, 67, 72, 74, 76]),
    'g': (43, [50, 55, 58, 62, 67, 70, 74, 77]),
    'a': (33, [45, 52, 57, 61, 64, 67, 69, 73]),
}
# Bar order, lead, bass articulation. '+' is the octave, '5' the fifth.
parts = [
    ('dbfc', '2.3.4.3.5..43.1.', '00..0.+.00..5.+.'),
    ('dbgc', '1234323412454342', '0.0.+.0.0.5.0.+.'),
    ('dbfa', '4131253141315643', '0.0+..0.0.+.5.00'),
    ('gbdc', '5..4.32.4..3.1.2', '000...+.000...+.'),
    ('bfgc', '3425146324356453', '0.+.0.5.0.+.0.5.'),
    ('dbca', '64..53..42..32.1', '00..0.5.00..0.+.'),
]


def emit(name, values):
    print(name + ':')
    for i in range(0, len(values), 16):
        print('    .byte ' + ','.join('$%02x' % (v & 255) for v in values[i:i+16]))


def main():
    # 16-bit phase increments. A silent voice is held high by the player.
    steps = [0] + [round(65536 * 440 * 2**((note-69)/12) * 208 / 1023000)
                   for note in range(33, 78)]
    emit('note_lo', steps)
    emit('note_hi', [s >> 8 for s in steps])
    for i, (changes, melody, rhythm) in enumerate(parts):
        assert len(melody) == len(rhythm) == 16
        lead, bass = [], []
        for j, chord in enumerate(changes):
            root, notes = chords[chord]
            for k, (n, b) in enumerate(zip(melody, rhythm)):
                if j == 3 and k > 11:
                    n = ['4','3','2','.'][k-12]
                lead.append(0 if n == '.' else notes[int(n)]-32)
                bass.append(0 if b == '.' else root+{'0':0, '5':7, '+':12}[b]-32)
        emit('part%d' % i, lead+bass)
    for op, name in [('<','score_lo'),('>','score_hi')]:
        print(name + ': .byte ' + ','.join(op+'part%d' % i for i in range(len(parts))))


if __name__ == '__main__':
    main()
