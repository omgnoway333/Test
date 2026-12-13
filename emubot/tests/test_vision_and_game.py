import numpy as np

from emubot.vision import Rect, find_blobs, find_templates, frame_diff, nearest
from fakes import (
    CONFIG, blank_screen, draw_cow, draw_hp_bar, draw_hp_orb, fill_slots, hide_sprite, make_game,
)


class StaticDevice:
    def __init__(self, img):
        self.img = img

    def screenshot(self):
        return self.img.copy()

    def tap(self, x, y):
        pass

    def swipe(self, *a, **k):
        pass


def test_find_blobs_returns_screen_coordinates():
    img = blank_screen()
    draw_cow(img, 300, 200)
    draw_cow(img, 800, 500)
    blobs = find_blobs(img, CONFIG["cow"]["hsv"], Rect.of(CONFIG["regions"]["game_view"]), min_area=200)
    centers = sorted(b.center for b in blobs)
    assert len(centers) == 2
    assert abs(centers[0][0] - 300) <= 2 and abs(centers[0][1] - 200) <= 2


def test_find_templates_finds_each_copy_once():
    img = blank_screen()
    sp = hide_sprite()
    for x, y in [(100, 100), (400, 300)]:
        img[y : y + sp.shape[0], x : x + sp.shape[1]] = sp
    found = find_templates(img, sp, threshold=0.9)
    assert sorted((m.rect.x, m.rect.y) for m in found) == [(100, 100), (400, 300)]


def test_frame_diff_and_nearest():
    a = blank_screen()
    assert frame_diff(a, a.copy()) == 0
    rects = [Rect(0, 0, 10, 10), Rect(100, 100, 10, 10)]
    assert nearest(rects, (90, 90)) == rects[1]
    assert nearest([], (0, 0)) is None


def test_inventory_count():
    img = blank_screen()
    game = make_game(StaticDevice(img))
    for n in (0, 5, 28):
        img = blank_screen()
        fill_slots(img, n, game)
        game.device.img = img
        game.refresh()
        assert game.inventory_count() == n
    assert game.inventory_full()


def test_cows_combat_and_hp():
    img = blank_screen()
    draw_cow(img, 300, 200)
    draw_cow(img, 640, 365)  # under the player: should be ignored
    draw_hp_orb(img, 0.5)
    game = make_game(StaticDevice(img))
    game.refresh()
    assert [c.center for c in game.find_cows()] == [(300, 200)]
    assert not game.hp_bar_visible()
    assert 0.45 <= game.hp_fraction() <= 0.55

    draw_hp_bar(img)
    game.device.img = img
    game.refresh()
    assert game.hp_bar_visible()
