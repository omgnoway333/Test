"""Screen-reading helpers: regions, colour masks and template matching."""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
from typing import Iterable, Sequence

import cv2
import numpy as np


@dataclass(frozen=True)
class Rect:
    x: int
    y: int
    w: int
    h: int

    @classmethod
    def of(cls, v: Sequence[int]) -> "Rect":
        x, y, w, h = (int(n) for n in v)
        return cls(x, y, w, h)

    @property
    def center(self) -> tuple[int, int]:
        return self.x + self.w // 2, self.y + self.h // 2

    @property
    def area(self) -> int:
        return self.w * self.h

    def crop(self, img: np.ndarray) -> np.ndarray:
        return img[self.y : self.y + self.h, self.x : self.x + self.w]

    def contains(self, x: int, y: int) -> bool:
        return self.x <= x < self.x + self.w and self.y <= y < self.y + self.h


@dataclass(frozen=True)
class Match:
    rect: Rect
    score: float

    @property
    def center(self) -> tuple[int, int]:
        return self.rect.center


def colour_mask(img: np.ndarray, hsv_ranges: Iterable[Sequence[Sequence[int]]]) -> np.ndarray:
    """Binary mask of pixels inside any of the given HSV [lower, upper] ranges."""
    hsv = cv2.cvtColor(img, cv2.COLOR_BGR2HSV)
    mask = np.zeros(img.shape[:2], np.uint8)
    for lower, upper in hsv_ranges:
        mask |= cv2.inRange(hsv, np.array(lower, np.uint8), np.array(upper, np.uint8))
    return mask


def find_blobs(
    img: np.ndarray,
    hsv_ranges: Iterable[Sequence[Sequence[int]]],
    region: Rect | None = None,
    min_area: int = 80,
    close_px: int = 5,
) -> list[Rect]:
    """Connected areas of the given colours, in full-screen coordinates, largest first."""
    ox, oy = (region.x, region.y) if region else (0, 0)
    sub = region.crop(img) if region else img
    mask = colour_mask(sub, hsv_ranges)
    if close_px > 0:
        kernel = np.ones((close_px, close_px), np.uint8)
        mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, kernel)
    n, _, stats, _ = cv2.connectedComponentsWithStats(mask)
    blobs = [
        Rect(ox + int(x), oy + int(y), int(w), int(h))
        for x, y, w, h, area in stats[1:n]
        if area >= min_area
    ]
    return sorted(blobs, key=lambda r: r.area, reverse=True)


def colour_fraction(img: np.ndarray, region: Rect, bgr: Sequence[int], tol: int = 30) -> float:
    """Share of pixels in region within `tol` (per channel) of a BGR colour."""
    sub = region.crop(img).astype(np.int16)
    close = np.all(np.abs(sub - np.array(bgr, np.int16)) <= tol, axis=2)
    return float(close.mean()) if close.size else 0.0


def find_templates(
    img: np.ndarray,
    template: np.ndarray,
    region: Rect | None = None,
    threshold: float = 0.85,
    limit: int = 20,
) -> list[Match]:
    """All non-overlapping places the template matches, best first."""
    ox, oy = (region.x, region.y) if region else (0, 0)
    sub = region.crop(img) if region else img
    th, tw = template.shape[:2]
    if sub.shape[0] < th or sub.shape[1] < tw:
        return []
    res = cv2.matchTemplate(sub, template, cv2.TM_CCOEFF_NORMED)
    matches: list[Match] = []
    for _ in range(limit):
        _, score, _, (x, y) = cv2.minMaxLoc(res)
        if score < threshold:
            break
        matches.append(Match(Rect(ox + x, oy + y, tw, th), float(score)))
        # blank out this hit so the next best is a different spot
        x0, y0 = max(0, x - tw // 2), max(0, y - th // 2)
        res[y0 : y + th // 2 + 1, x0 : x + tw // 2 + 1] = -1
    return matches


def find_template(img, template, region=None, threshold=0.85) -> Match | None:
    found = find_templates(img, template, region, threshold, limit=1)
    return found[0] if found else None


def frame_diff(a: np.ndarray, b: np.ndarray, region: Rect | None = None) -> float:
    """Mean absolute difference (0-255) between two frames, optionally in a region."""
    if region:
        a, b = region.crop(a), region.crop(b)
    return float(cv2.absdiff(a, b).mean())


def nearest(rects: Iterable[Rect], point: tuple[int, int]) -> Rect | None:
    px, py = point
    return min(rects, key=lambda r: (r.center[0] - px) ** 2 + (r.center[1] - py) ** 2, default=None)


class TemplateLibrary:
    """Loads reference images from a folder by name (cowhide_ground -> cowhide_ground.png)."""

    def __init__(self, folder: str | Path):
        self.folder = Path(folder)
        self._cache: dict[str, np.ndarray] = {}

    def get(self, name: str) -> np.ndarray:
        if name not in self._cache:
            path = self.folder / f"{name}.png"
            img = cv2.imread(str(path), cv2.IMREAD_COLOR) if path.is_file() else None
            if img is None:
                raise FileNotFoundError(
                    f"template '{name}' missing: capture it with "
                    f"`python -m emubot crop --name {name} --rect x,y,w,h` (expected {path})"
                )
            self._cache[name] = img
        return self._cache[name]

    def put(self, name: str, img: np.ndarray) -> None:
        self._cache[name] = img
