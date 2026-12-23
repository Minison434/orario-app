#!/usr/bin/env python3
"""Builds the Orario app icon and launch mark from one geometry description.

Usage: build_icons.py [--variant a1|a2|a3|b|c] [--sheet OUT.png]

Writes the SVG sources, the Android vectors and PNGs, the iOS icon and
launch images and the store icon. Running it twice gives the same files.
SVG is rasterised with headless Chromium; set CHROME to override its path.
"""
import argparse
import glob
import json
import math
import os
import subprocess
import tempfile

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
RES = 'android/app/src/main/res'
ASSETS = 'ios/Runner/Assets.xcassets'

SELECTED = 'a1'

GREEN = '#1F4D2B'
CREAM = '#FBF7EF'
GROOVE = '#E3DAC3'
YELLOW = '#FFD447'
RIM = '#E3DBC6'
LIGHT_BG = '#FBF7EF'
DARK_BG = '#11140F'

# All geometry lives on the 108x108 canvas of an Android adaptive icon.
C = 54.0
PLATE_R = 29.0      # inside the 66 dp safe circle
GROOVE_OUT = 26.6
GROOVE_IN = 25.0
DISC_R = 36.0       # green backdrop of the launch mark: 2/3 of the canvas

# Variant A: the plate is the clock face, its centre is the centre of the icon.
CLOCK_R = 31.0      # plate, inside the 66 dp safe circle
RIM_OUT = 29.0      # thin rim that makes the circle read as a plate
RIM_IN = 27.8
HUB_R = 3.6         # where the two handles meet
DOT_R = 2.3
FORK_LEN = 20.0     # hour hand
KNIFE_LEN = 23.1    # minute hand, the tip stays 12 % of the diameter inside
HANDLE = 1.8        # half width of both handles
# name: fork angle, knife angle, hour ticks, handle tail behind the centre
CLOCKS = {
    'a1': (-60, 55, True, 0),
    'a2': (-60, 55, False, 4.0),
    'a3': (-66, 46, True, 0),
}
VARIANTS = tuple(CLOCKS) + ('b', 'c')

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}
MARK_DP = 80        # launch mark size below Android 12 and on iOS


def num(v):
    s = '%.2f' % v
    s = s.rstrip('0').rstrip('.')
    return '0' if s == '-0' else s


def circle(r, cx=C, cy=C):
    return 'M%s,%sa%s,%s 0 1,0 %s,0a%s,%s 0 1,0 -%s,0z' % (
        num(cx - r), num(cy), num(r), num(r), num(2 * r), num(r), num(r), num(2 * r))


def polar(deg, d):
    """Point at distance d from the centre; 0 degrees is 12 o'clock."""
    a = math.radians(deg)
    return C + d * math.sin(a), C - d * math.cos(a)


def hand(deg, commands):
    """Path turned around the centre, drawn pointing up: (x across, d out)."""
    a = math.radians(deg)
    out = []
    for cmd, points in commands:
        pts = []
        for x, d in points:
            px = C + x * math.cos(a) + d * math.sin(a)
            py = C + x * math.sin(a) - d * math.cos(a)
            pts.append('%s,%s' % (num(px), num(py)))
        out.append(cmd + ' '.join(pts))
    return ''.join(out) + 'z'


def handle_end(tail):
    """Rounded end of a handle, closing the outline from right to left."""
    h = HANDLE
    return [('L', [(h, -tail)]),
            ('Q', [(h, -tail - h), (0, -tail - h)]),
            ('Q', [(-h, -tail - h), (-h, -tail)])]


def fork(deg, tail):
    h, top = HANDLE, FORK_LEN
    neck, slot, tip = top - 10, top - 6.2, top - 1.4
    return hand(deg, [
        ('M', [(-h, -tail)]),
        ('L', [(-h, neck - 1.5)]),
        ('C', [(-h, neck + 0.8), (-6.8, neck), (-6.8, neck + 3)]),
        ('L', [(-6.8, tip)]),
        ('Q', [(-6.8, top), (-5.3, top)]),
        ('Q', [(-3.9, top), (-3.9, tip)]),
        ('L', [(-3.9, slot)]),
        ('Q', [(-2.7, slot - 1.4), (-1.5, slot)]),
        ('L', [(-1.5, tip)]),
        ('Q', [(-1.5, top), (0, top)]),
        ('Q', [(1.5, top), (1.5, tip)]),
        ('L', [(1.5, slot)]),
        ('Q', [(2.7, slot - 1.4), (3.9, slot)]),
        ('L', [(3.9, tip)]),
        ('Q', [(3.9, top), (5.3, top)]),
        ('Q', [(6.8, top), (6.8, tip)]),
        ('L', [(6.8, neck + 3)]),
        ('C', [(6.8, neck), (h, neck + 0.8), (h, neck - 1.5)]),
    ] + handle_end(tail))


def knife(deg, tail):
    h, top = HANDLE, KNIFE_LEN
    heel = 9.6
    return hand(deg, [
        ('M', [(-h, -tail)]),
        ('L', [(-h, heel)]),
        ('L', [(-2.6, heel + 0.6)]),
        ('L', [(-2.6, top - 1)]),
        ('Q', [(-2.6, top + 0.3), (-1.2, top - 0.2)]),
        ('C', [(2.8, top - 2), (4.8, top - 6), (4.8, top - 10)]),
        ('Q', [(4.8, heel), (h, heel - 0.4)]),
    ] + handle_end(tail))


def tick(deg):
    return hand(deg, [('M', [(-0.9, 23.8)]), ('L', [(-0.9, 26)]),
                      ('Q', [(-0.9, 26.9), (0, 26.9)]),
                      ('Q', [(0.9, 26.9), (0.9, 26)]),
                      ('L', [(0.9, 23.8)]), ('Q', [(0.9, 22.9), (0, 22.9)]),
                      ('Q', [(-0.9, 22.9), (-0.9, 23.8)])])


def clock(name):
    """Fork and knife as the hands of a clock drawn on the plate."""
    fork_deg, knife_deg, ticked, tail = CLOCKS[name]
    ticks = [tick(deg) for deg in (0, 90, 180, 270)] if ticked else []
    hands = [fork(fork_deg, tail), knife(knife_deg, tail), circle(HUB_R)]
    colour = ([(circle(CLOCK_R), CREAM),
               (circle(RIM_OUT) + circle(RIM_IN), RIM)]
              + [(d, RIM) for d in ticks]
              + [(d, GREEN) for d in hands]
              + [(circle(DOT_R), YELLOW)])
    # One colour: line art, so the rim, the ticks and the hub are all drawn.
    mono = [circle(CLOCK_R) + circle(CLOCK_R - 2.6)] + ticks + hands
    return colour, mono


def sector(start, end, r):
    x0, y0 = polar(start, r)
    x1, y1 = polar(end, r)
    return 'M%s,%sL%s,%sA%s,%s 0 %d,1 %s,%sz' % (
        num(C), num(C), num(x0), num(y0), num(r), num(r),
        1 if end - start > 180 else 0, num(x1), num(y1))


def plate():
    return [(circle(PLATE_R), CREAM),
            (circle(GROOVE_OUT) + circle(GROOVE_IN), GROOVE)]


def variant(name):
    """Returns (coloured layers, shapes of the one-colour picture)."""
    if name in CLOCKS:
        return clock(name)
    groove = [circle(GROOVE_OUT), circle(GROOVE_IN)]
    if name == 'b':  # kitchen timer in the well of the plate
        wedge = sector(0, 120, 20)
        return ([(circle(PLATE_R), CREAM), (circle(22.5), GREEN), (wedge, YELLOW)],
                [silhouette([circle(23.5), circle(20.5), sector(0, 120, 17)])])
    # c: a clock face on the plate with one yellow time mark at 12
    ticks = [circle(3.6, *polar(deg, 19.5)) for deg in (90, 180, 270)]
    mark = hand(0, [('M', [(-4, 12)]), ('L', [(-4, 21)]),
                    ('Q', [(-4, 25), (0, 25)]), ('Q', [(4, 25), (4, 21)]),
                    ('L', [(4, 12)]), ('Q', [(4, 8), (0, 8)]),
                    ('Q', [(-4, 8), (-4, 12)])])
    return (plate() + [(d, GREEN) for d in ticks] + [(mark, YELLOW)],
            [silhouette(groove + ticks + [mark])])


def rule(d):
    # A ring is written as two circles; the even-odd rule keeps its hole open.
    return ' fill-rule="evenodd"' if d.count('M') > 1 else ''


def svg(layers, view, size, background=''):
    """view: side of the square cut from the middle of the canvas."""
    o = (108 - view) / 2
    body = ''.join('<path d="%s" fill="%s"%s/>\n' % (d, c, rule(d)) for d, c in layers)
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" '
            'viewBox="%s %s %s %s">\n%s%s</svg>\n'
            % (size, size, num(o), num(o), num(view), num(view), background, body))


def full_bleed(layers, view, size=1024):
    bg = '<rect width="108" height="108" fill="%s"/>\n' % GREEN
    return svg(layers, view, size, bg)


def mark_layers(layers):
    return [(circle(DISC_R), GREEN)] + layers


def silhouette(holes):
    return circle(PLATE_R) + ''.join(holes)


def vector(paths, size_dp, scale=1):
    """scale shrinks the drawing around the middle of the unchanged canvas."""
    out = ['<?xml version="1.0" encoding="utf-8"?>',
           '<!-- Generated by tools/icon/build_icons.py -->',
           '<vector xmlns:android="http://schemas.android.com/apk/res/android"',
           '    android:width="%ddp"' % size_dp,
           '    android:height="%ddp"' % size_dp,
           '    android:viewportWidth="108"',
           '    android:viewportHeight="108">']
    if scale != 1:
        out.append('    <group')
        out.append('        android:pivotX="54"')
        out.append('        android:pivotY="54"')
        out.append('        android:scaleX="%s"' % num(scale))
        out.append('        android:scaleY="%s">' % num(scale))
    for d, colour in paths:
        out.append('    <path')
        out.append('        android:fillColor="%s"' % colour)
        if d.count('M') > 1:
            out.append('        android:fillType="evenOdd"')
        out.append('        android:pathData="%s" />' % d)
    if scale != 1:
        out.append('    </group>')
    out.append('</vector>')
    return '\n'.join(out) + '\n'


def write(path, text):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)


def save(image, path):
    full = os.path.join(ROOT, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    image.save(full, 'PNG')


def chrome_path():
    if os.environ.get('CHROME'):
        return os.environ['CHROME']
    found = sorted(glob.glob(
        os.path.expanduser('~/.cache/ms-playwright/chromium_headless_shell-1260/**/chrome-headless-shell'),
        recursive=True))
    if not found:
        raise SystemExit('chrome-headless-shell not found, set CHROME')
    return found[0]


def render(source, size=2048):
    """Rasterises an SVG of the given pixel size to a transparent RGBA image."""
    with tempfile.TemporaryDirectory() as tmp:
        page = os.path.join(tmp, 'in.svg')
        shot = os.path.join(tmp, 'out.png')
        with open(page, 'w', encoding='utf-8') as f:
            f.write(source)
        subprocess.run(
            [chrome_path(), '--no-sandbox', '--disable-gpu', '--hide-scrollbars',
             '--force-device-scale-factor=1', '--default-background-color=00000000',
             '--user-data-dir=' + os.path.join(tmp, 'profile'),
             '--window-size=%d,%d' % (size, size), '--screenshot=' + shot,
             'file://' + page],
            check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=60)
        return Image.open(shot).convert('RGBA')


def scaled(image, px):
    return image.resize((px, px), Image.LANCZOS)


def shaped(image, px, radius, margin=0.0):
    """Masks a square picture: radius is a share of the side, 0.5 is a circle."""
    big = 1024
    inner = round(big * (1 - 2 * margin))
    mask = Image.new('L', (big, big), 0)
    canvas = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    at = (big - inner) // 2
    canvas.paste(image.resize((inner, inner), Image.LANCZOS), (at, at))
    ImageDraw.Draw(mask).rounded_rectangle(
        (at, at, at + inner - 1, at + inner - 1), radius=inner * radius, fill=255)
    canvas.putalpha(mask)
    return scaled(canvas, px)


def android(name):
    layers, mono = variant(name)
    write(RES + '/mipmap-anydpi-v26/ic_launcher.xml',
          '<?xml version="1.0" encoding="utf-8"?>\n'
          '<!-- Generated by tools/icon/build_icons.py -->\n'
          '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
          '    <background android:drawable="@color/ic_launcher_background" />\n'
          '    <foreground android:drawable="@drawable/ic_launcher_foreground" />\n'
          '    <monochrome android:drawable="@drawable/ic_launcher_monochrome" />\n'
          '</adaptive-icon>\n')
    write(RES + '/drawable/ic_launcher_foreground.xml', vector(layers, 108))
    write(RES + '/drawable/ic_launcher_monochrome.xml',
          vector([(d, '#FFFFFF') for d in mono], 108))
    # Android 12+ splash icon: a 288 dp canvas, the disc takes half of the
    # inner 2/3 that the system shows.
    write(RES + '/drawable/splash_icon.xml',
          vector(mark_layers(layers), 288, scale=0.5))

    legacy = render(full_bleed(layers, 72, 2048))
    mark = render(svg(mark_layers(layers), 2 * DISC_R, 2048))
    for density, k in DENSITIES.items():
        save(shaped(legacy, round(48 * k), 0.18, margin=2 / 48),
             '%s/mipmap-%s/ic_launcher.png' % (RES, density))
        save(scaled(mark, round(MARK_DP * k)),
             '%s/drawable-%s/launch_mark.png' % (RES, density))


def ios(name):
    layers, _ = variant(name)
    # A wider cut than on Android: iOS does not crop the picture itself.
    square = render(full_bleed(layers, 78, 2048)).convert('RGB')
    folder = ASSETS + '/AppIcon.appiconset'
    with open(os.path.join(ROOT, folder, 'Contents.json'), encoding='utf-8') as f:
        images = json.load(f)['images']
    for item in images:
        px = round(float(item['size'].split('x')[0]) * int(item['scale'][0]))
        save(scaled(square, px), folder + '/' + item['filename'])
    save(scaled(square, 512), 'build/icon-512.png')

    mark = render(svg(mark_layers(layers), 2 * DISC_R, 2048))
    for k, suffix in ((1, ''), (2, '@2x'), (3, '@3x')):
        save(scaled(mark, MARK_DP * k),
             '%s/LaunchImage.imageset/LaunchImage%s.png' % (ASSETS, suffix))


def sources():
    for name in VARIANTS:
        write('tools/icon/variant_%s.svg' % name, full_bleed(variant(name)[0], 72))


def sheet(path, chosen):
    """Acceptance sheet: the clock variants, masks, sizes and launch screen."""
    width, row = 2060, 560
    out = Image.new('RGB', (width, len(CLOCKS) * row + 720), '#8A8F88')
    draw = ImageDraw.Draw(out)
    font = ImageFont.load_default(size=28)

    def put(image, x, y):
        out.paste(image, (x, y), image)

    for i, name in enumerate(CLOCKS):
        layers, mono_paths = variant(name)
        picture = render(full_bleed(layers, 72, 2048))
        mono = render(svg([(d, '#203A28') for d in mono_paths], 72, 1024), 1024)
        y = i * row
        label = name.upper() + (' (selected)' if name == chosen else '')
        draw.text((20, y + 6), label, fill='black', font=font)
        put(shaped(picture, 512, 0.2), 20, y + 40)
        put(shaped(picture, 512, 0.5), 552, y + 40)
        for j, bg in enumerate((LIGHT_BG, DARK_BG)):
            top = y + 40 + j * 130
            draw.rectangle((1090, top, 1530, top + 122), fill=bg)
            x = 1106
            for px in (96, 48):
                for radius in (0.5, 0.2):
                    put(shaped(picture, px, radius), x, top + (122 - px) // 2)
                    x += px + 16
        draw.rectangle((1090, y + 310, 1530, y + 550), fill='#CFE3D2')
        put(scaled(mono, 230), 1100, y + 315)
        put(scaled(mono, 96), 1340, y + 382)
        put(scaled(mono, 48), 1460, y + 406)
        # 48 px enlarged without smoothing: what really survives.
        small = shaped(picture, 48, 0.5).resize((384, 384), Image.NEAREST)
        put(small, 1600, y + 90)
        draw.text((1600, y + 50), '48 px x8', fill='black', font=font)

    # One pixel of the screen mock is one dp.
    layers, _ = variant(chosen)
    disc = render(svg(mark_layers(layers), 2 * DISC_R, 2048))
    top = len(CLOCKS) * row
    draw.text((20, top + 6), 'Launch screen, %s: light / dark (1 px = 1 dp)'
              % chosen.upper(), fill='black', font=font)
    for j, bg in enumerate((LIGHT_BG, DARK_BG)):
        x = 180 + j * 450
        draw.rectangle((x, top + 50, x + 360, top + 690), fill=bg)
        put(scaled(disc, MARK_DP), x + (360 - MARK_DP) // 2,
            top + 50 + (640 - MARK_DP) // 2)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    out.save(path, 'PNG')


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('--variant', choices=VARIANTS, default=SELECTED)
    parser.add_argument('--sheet', help='also write the acceptance sheet here')
    args = parser.parse_args()
    sources()
    android(args.variant)
    ios(args.variant)
    if args.sheet:
        sheet(args.sheet, args.variant)


if __name__ == '__main__':
    main()
