import io, subprocess, os

# The M alone, white on transparency, centred in a 288dp canvas with the mark
# at 42% of the width: the Android 12 splash draws its icon inside a 192dp
# circle, so this leaves the mark comfortably inside that circle's safe area
# instead of touching its edge.
S = 0.42 * 288 / 97.0
CX, CY = (47 + 144) / 2.0, (59 + 132) / 2.0
TX, TY = 144 - CX * S, 144 - CY * S

svg = (
    '<svg xmlns="http://www.w3.org/2000/svg" width="288" height="288" viewBox="0 0 288 288">\n'
    '  <g transform="translate(%.4f,%.4f) scale(%.6f)">\n' % (TX, TY, S) +
    '    <path d="M47 132 V74 A15 15 0 0 1 62 59 L95.5 92 L129 59 A15 15 0 0 1 144 74 V132 H115 V116 L95.5 131 L76 116 V132 Z" fill="#ffffff"/>\n'
    '  </g>\n</svg>\n'
)
io.open('/tmp/splash.svg', 'w').write(svg)

base = '/downloads/moneyday_flutter/android/app/src/main/res'
densities = [('mdpi', 288), ('hdpi', 432), ('xhdpi', 576), ('xxhdpi', 864), ('xxxhdpi', 1152)]
subprocess.run(['magick', '-background', 'none', '/tmp/splash.svg', '-resize', '1152x1152', '/tmp/splash_master.png'], check=True)
for name, px in densities:
    out = '%s/drawable-%s/splash_mark.png' % (base, name)
    subprocess.run(['magick', '/tmp/splash_master.png', '-resize', '%dx%d' % (px, px), out], check=True)
    print(out, os.path.getsize(out))
