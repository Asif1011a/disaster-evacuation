"""Draws the app icon for Android versions before 8. Newer ones use the vector in res/drawable.

Run from the project folder: python tool/icon.py (needs Pillow)
"""
import math

from PIL import Image, ImageDraw

BLUE, WHITE, GREEN = (37, 99, 235, 255), (255, 255, 255, 255), (18, 161, 80, 255)
BIG = 1024


def cubic(a, b, c, d, steps=40):
    for i in range(steps + 1):
        t, u = i / steps, 1 - i / steps
        yield tuple(u**3 * a[k] + 3 * u * u * t * b[k] + 3 * u * t * t * c[k] + t**3 * d[k] for k in (0, 1))


def draw():
    image = Image.new("RGBA", (BIG, BIG))
    pen, s = ImageDraw.Draw(image), BIG / 100
    up = lambda points: [(x * s, y * s) for x, y in points]
    pen.rounded_rectangle((0, 0, BIG - 1, BIG - 1), 22 * s, fill=BLUE)
    top = [(50 - 25 * math.cos(math.radians(a)), 42 - 25 * math.sin(math.radians(a))) for a in range(0, 181, 3)]
    pen.polygon(up([*cubic((50, 84), (41, 73), (25, 59), (25, 42)), *top, *cubic((75, 42), (75, 59), (59, 73), (50, 84))]), fill=WHITE)
    for line in ([(50, 55), (50, 31)], [(39, 41.5), (50, 30.5)], [(50, 30.5), (61, 41.5)]):
        pen.line(up(line), fill=GREEN, width=round(7.5 * s))
        for x, y in up(line):
            r = 3.75 * s
            pen.ellipse((x - r, y - r, x + r, y + r), fill=GREEN)
    return image


if __name__ == "__main__":
    icon = draw()
    for name, size in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        path = f"android/app/src/main/res/mipmap-{name}/ic_launcher.png"
        icon.resize((size, size), Image.LANCZOS).save(path)
        print(path)
