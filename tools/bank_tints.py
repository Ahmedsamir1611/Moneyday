#!/usr/bin/env python3
"""Writes lib/data/bank_tints.dart from the banks' own logos.

A bank's colour is its logo's colour, read from the picture the app already
ships rather than chosen by hand. The dominant colour is the most frequent
colour that is neither near-white nor near-black, so a logo's background and
its outline do not decide the brand colour.

Run after adding a logo:  python3 tools/bank_tints.py
"""
import colorsys
import os
from collections import Counter

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, 'assets', 'banks')
OUT = os.path.join(ROOT, 'lib', 'data', 'bank_tints.dart')


def dominant(path):
    img = Image.open(path).convert('RGBA')
    img.thumbnail((96, 96))
    counts = Counter()
    for r, g, b, a in img.getdata():
        if a < 200:
            continue
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        # near-white, near-black and greys are not a brand colour
        if l > 0.92 or l < 0.08 or s < 0.18:
            continue
        # quantise so anti-aliasing does not split one colour into many
        key = (r // 16 * 16, g // 16 * 16, b // 16 * 16)
        counts[key] += 1
    if not counts:
        return None
    (r, g, b), _ = counts.most_common(1)[0]
    return r, g, b


def main():
    rows = []
    for name in sorted(os.listdir(ASSETS)):
        if not name.endswith('.png'):
            continue
        bank = name[:-4]
        rgb = dominant(os.path.join(ASSETS, name))
        if rgb is None:
            continue
        rows.append((bank, rgb))
    with open(OUT, 'w') as f:
        f.write('// Generated from assets/banks by tools/bank_tints.py. Do not edit by hand.\n\n')
        f.write('/// Each bank\'s own colour, read from its logo.\n')
        f.write('const Map<String, int> kBankTints = <String, int>{\n')
        for bank, (r, g, b) in rows:
            f.write("  '%s': 0xFF%02X%02X%02X,\n" % (bank, r, g, b))
        f.write('};\n')
    print('wrote', len(rows), 'bank colours')


if __name__ == '__main__':
    main()
