"""Rule-based digit check for large, clearly visible circular speed-limit signs.

The detector localizes close-up speed signs but often confuses their digits (for example 60 read as 40),
because training images are mostly distant dash-cam views. When a speed-limit box is large enough to read,
this module segments the black digits inside the red ring and identifies the leading digit from its shape
(number of enclosed holes, hole position, ink distribution). It returns ``None`` whenever the pattern is not
a clean two-digit 40/50/60/70/80 so the detector's class is kept. The result is only a suggestion; the user
still confirms the label and staff still review it.
"""
from __future__ import annotations

from dataclasses import dataclass

SPEEDS = (40, 50, 60, 70, 80)
MIN_SIDE_PX = 40
SIZE = 160


@dataclass(frozen=True)
class DigitShape:
    holes: tuple[float, ...]  # vertical centre of each enclosed hole, 0 = top of digit, 1 = bottom
    ink_cy: float             # vertical centre of the digit's ink
    bottom_ink: float         # share of ink in the lower third
    top_fill: float           # widest ink run in the top band relative to digit width (bar of 5/7)
    left_gap: float           # share of rows at 50-80% height without ink on the left (open bowl of 5)


def _shape(component, cv2, np) -> DigitShape | None:
    contours, hierarchy = cv2.findContours(component, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    if hierarchy is None:
        return None
    height = component.shape[0]
    outer_area = max((cv2.contourArea(c) for c, h in zip(contours, hierarchy[0]) if h[3] < 0), default=0)
    if outer_area <= 0:
        return None
    holes = []
    for contour, info in zip(contours, hierarchy[0]):
        if info[3] >= 0 and cv2.contourArea(contour) >= 0.015 * outer_area:
            moments = cv2.moments(contour)
            if moments["m00"]:
                holes.append(moments["m01"] / moments["m00"] / height)
    ys = np.nonzero(component)[0]
    inner = component[2:-2, 2:-2] > 0
    band = inner[: max(1, round(inner.shape[0] * 0.15))]
    top_fill = max(_longest_run(row) for row in band) / inner.shape[1]
    rows = inner[round(inner.shape[0] * 0.5): round(inner.shape[0] * 0.8), : max(1, round(inner.shape[1] * 0.3))]
    left_gap = float((~rows.any(axis=1)).mean()) if rows.size else 0.0
    return DigitShape(tuple(sorted(holes)), float(ys.mean()) / height, float((ys > height * 2 / 3).mean()),
                      top_fill, left_gap)


def _longest_run(row) -> int:
    best = current = 0
    for value in row:
        current = current + 1 if value else 0
        best = max(best, current)
    return best


def digit_shapes(image, box) -> list[DigitShape] | None:
    """Segment the two digits of a speed sign; None when the crop is too small or not a clean pattern."""
    try:
        import cv2
        import numpy as np
    except ImportError:
        return None
    x1, y1, x2, y2 = (int(round(v)) for v in box)
    if min(x2 - x1, y2 - y1) < MIN_SIDE_PX:
        return None
    crop = np.asarray(image.crop((x1, y1, x2, y2)).convert("RGB").resize((SIZE, SIZE)))
    gray = cv2.cvtColor(crop, cv2.COLOR_RGB2GRAY)
    hsv = cv2.cvtColor(crop, cv2.COLOR_RGB2HSV)
    # Inner field of the sign: a centred disc without red ring pixels, which drops pole and background.
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    disc = ((xx - SIZE / 2) ** 2 + (yy - SIZE / 2) ** 2) <= (SIZE * 0.36) ** 2
    red = ((hsv[..., 0] < 12) | (hsv[..., 0] > 165)) & (hsv[..., 1] > 90) & (hsv[..., 2] > 60)
    inner = disc & ~red
    values = gray[inner]
    if values.size < 2000:
        return None
    threshold, _ = cv2.threshold(values.reshape(-1, 1), 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    dark, light = values[values < threshold], values[values >= threshold]
    if not dark.size or not light.size or light.mean() - dark.mean() < 60:
        return None  # digits must be clearly darker than the white field
    # Saturation is unreliable for near-black pixels, so the digits are taken by brightness only.
    ink = ((gray < threshold) & inner).astype(np.uint8) * 255
    ink = cv2.morphologyEx(ink, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    count, labels, stats, _ = cv2.connectedComponentsWithStats(ink, 8)
    digits = [i for i in range(1, count)
              if 0.2 * SIZE <= stats[i, cv2.CC_STAT_HEIGHT] <= 0.7 * SIZE and stats[i, cv2.CC_STAT_AREA] >= 120
              and stats[i, cv2.CC_STAT_WIDTH] >= 10]
    if len(digits) != 2:
        return None
    digits.sort(key=lambda i: stats[i, cv2.CC_STAT_LEFT])
    heights = [stats[i, cv2.CC_STAT_HEIGHT] for i in digits]
    tops = [stats[i, cv2.CC_STAT_TOP] for i in digits]
    if max(heights) > 1.3 * min(heights) or abs(tops[0] - tops[1]) > 0.25 * max(heights):
        return None
    shapes = []
    for i in digits:
        x, y, w, h = (stats[i, k] for k in (cv2.CC_STAT_LEFT, cv2.CC_STAT_TOP, cv2.CC_STAT_WIDTH, cv2.CC_STAT_HEIGHT))
        component = (labels[y:y + h, x:x + w] == i).astype(np.uint8) * 255
        component = cv2.copyMakeBorder(component, 2, 2, 2, 2, cv2.BORDER_CONSTANT, value=0)
        shape = _shape(component, cv2, np)
        if shape is None:
            return None
        shapes.append(shape)
    return shapes


def classify(shapes: list[DigitShape]) -> int | None:
    lead, zero = shapes
    if len(zero.holes) != 1 or not 0.35 <= zero.holes[0] <= 0.65:
        return None  # the second digit must look like 0
    if len(lead.holes) == 2:
        upper, lower = lead.holes
        return 80 if upper < 0.45 and lower > 0.55 else None
    if len(lead.holes) == 1:
        if lead.holes[0] >= 0.6:
            return 60
        if lead.holes[0] <= 0.55 and lead.top_fill < 0.6:
            return 40
        return None
    # No enclosed hole: 5 and 7 have a full top bar; an open-top 4 does not.
    if lead.top_fill < 0.4:
        return 40 if lead.ink_cy >= 0.52 else None
    if lead.ink_cy < 0.45 and lead.bottom_ink < 0.25:
        return 70
    if lead.ink_cy >= 0.47 and lead.bottom_ink >= 0.3 and lead.left_gap >= 0.25:
        return 50  # the lower bowl of 5 is open on the left; a 6 with a broken loop is not
    return None


def read_speed(image, box) -> int | None:
    """Return 40/50/60/70/80 for a clear speed sign inside ``box`` (pixel xyxy), else None."""
    shapes = digit_shapes(image, box)
    return classify(shapes) if shapes else None
