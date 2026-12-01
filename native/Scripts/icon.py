#!/usr/bin/env python3
"""Draws the app icon: a shelf of four compartments, one of them empty.

Three things are in their place, the fourth is out; its place is outlined in the orange the app
uses for everything that is out. Writes the light, dark and tinted picture into the asset
catalog. Needs Pillow.

    python3 Scripts/icon.py
"""
import math
import os

from PIL import Image, ImageDraw

SIZE = 1024
# Drawn larger and scaled down, for smooth edges.
SCALE = 4

LOOKS = {
    "icon.png": dict(
        ground="#FBF6EF", frame="#124E5A", box_a="#1D6B7A", label="#FBF6EF", box_b="#4E9BA3",
        box_c="#124E5A", box_d="#2F6B4A", gap_fill="#FBE7D6", gap_line="#A84A12"),
    "icon-dark.png": dict(
        ground="#1C1613", frame="#7CC3CB", box_a="#4E9BA3", label="#1C1613", box_b="#B5E3EA",
        box_c="#4E9BA3", box_d="#B9BF93", gap_fill="#4A2A12", gap_line="#F0A66A"),
    # Shades of grey: the system colours them in the tint the person chose.
    "icon-tinted.png": dict(
        ground="#1C1C1E", frame="#E8E8EA", box_a="#BDBDC2", label="#1C1C1E", box_b="#8E8E93",
        box_c="#D6D6DA", box_d="#A5A5AA", gap_fill="#1C1C1E", gap_line="#E8E8EA"),
}


def outline(x, y, w, h, r, step=1.0):
    """Points along a rounded rectangle, clockwise from the start of its top edge."""
    points = []

    def line(x0, y0, x1, y1):
        n = max(int(math.hypot(x1 - x0, y1 - y0) / step), 1)
        points.extend((x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n))

    def arc(cx, cy, start):
        n = max(int(r * math.pi / 2 / step), 1)
        for i in range(n):
            a = math.radians(start + 90 * i / n)
            points.append((cx + r * math.cos(a), cy + r * math.sin(a)))

    line(x + r, y, x + w - r, y)
    arc(x + w - r, y + r, -90)
    line(x + w, y + r, x + w, y + h - r)
    arc(x + w - r, y + h - r, 0)
    line(x + w - r, y + h, x + r, y + h)
    arc(x + r, y + h - r, 90)
    line(x, y + h - r, x, y + r)
    arc(x + r, y + r, 180)
    return points


def draw(look):
    image = Image.new("RGB", (SIZE * SCALE, SIZE * SCALE), look["ground"])
    pen = ImageDraw.Draw(image)

    def s(*values):
        return [v * SCALE for v in values]

    def box(x, y, w, h, r, fill):
        pen.rounded_rectangle(s(x, y, x + w, y + h), radius=r * SCALE, fill=fill)

    # The empty place: filled softly, outlined in dashes with round ends.
    box(580, 608, 184, 172, 28, look["gap_fill"])
    points = outline(580, 608, 184, 172, 28)
    dash, gap, width = 30, 22, 16
    position = 0
    while position < len(points):
        stroke = points[position:position + dash + 1]
        pen.line([(px * SCALE, py * SCALE) for px, py in stroke], fill=look["gap_line"], width=width * SCALE, joint="curve")
        for px, py in (stroke[0], stroke[-1]):
            pen.ellipse(s(px - width / 2, py - width / 2, px + width / 2, py + width / 2), fill=look["gap_line"])
        position += dash + gap

    # What is in its place.
    box(260, 316, 184, 172, 28, look["box_a"])
    box(320, 376, 64, 40, 12, look["label"])
    box(572, 372, 92, 116, 20, look["box_b"])
    box(680, 328, 92, 160, 20, look["box_c"])
    box(252, 676, 200, 132, 26, look["box_d"])

    # The shelf, over the feet of the boxes.
    pen.rounded_rectangle(s(168, 168, 856, 856), radius=112 * SCALE, outline=look["frame"], width=48 * SCALE)
    pen.rectangle(s(488, 216, 536, 808), fill=look["frame"])
    pen.rectangle(s(216, 488, 808, 536), fill=look["frame"])

    return image.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    folder = os.path.join(os.path.dirname(__file__), "..", "App", "Assets.xcassets", "AppIcon.appiconset")
    for name, look in LOOKS.items():
        draw(look).save(os.path.join(folder, name), optimize=True)
        print("wrote", name)


if __name__ == "__main__":
    main()
