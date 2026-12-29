"""Takes the pictures of the page for the manual, and notes where the numbered marks go.

    python docs/manual/screenshots.py

Needs Python with Playwright. It uses the Microsoft Edge that comes with Windows, so no browser
has to be downloaded. Build ui/model.js first (cargo run --bin build_ui, in model/).
"""

import json
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).parents[2]
FIGURES = Path(__file__).parent / "figures"
places = {}


def shoot(page, name, first, last, marks, pad=10, below=None):
    """Saves the page from element `first` to element `last`. `marks` lists (selector, x, y),
    where x and y say which spot of that element the mark points at, from 0 to 1."""
    a, b = page.locator(first).first.bounding_box(), page.locator(last).last.bounding_box()
    left = max(0, min(a["x"], b["x"]) - pad)
    top = max(0, a["y"] - pad)
    wide = max(a["x"] + a["width"], b["x"] + b["width"]) + pad - left
    high = b["y"] + b["height"] + (pad if below is None else below) - top
    page.screenshot(path=FIGURES / f"{name}.png", full_page=True,
                    clip={"x": left, "y": top, "width": wide, "height": high})
    spots = []
    for selector, x, y in marks:
        box = page.locator(selector).first.bounding_box()
        spots.append([(box["x"] + box["width"] * x - left) / wide, (box["y"] + box["height"] * y - top) / high])
    places[name] = {"ratio": high / wide, "wide": wide, "marks": spots}
    print(name, round(wide), "x", round(high))


with sync_playwright() as p:
    browser = p.chromium.launch(channel="msedge")
    # Tall enough that nothing scrolls, so places on the screen are places in the picture.
    page = browser.new_page(viewport={"width": 840, "height": 1500}, device_scale_factor=2,
                            reduced_motion="reduce")
    # The same luck roll every time (236), so the text of the manual fits the pictures.
    page.add_init_script("Math.random = () => 0.5")
    page.goto((ROOT / "ui/index.html").as_uri())
    page.wait_for_selector(".move")

    page.click('[data-move="0"]')
    page.wait_for_selector("#body1 .badge")
    shoot(page, "battle", "header", "#restart", [
        ("#mission", -0.006, 0.5), ("#health1", 1.12, 0.5), ("#body1 .badge", 1.17, 0.5),
        ("#said [data-hit]", 1.3, 0.5), ('[data-move="0"]', 0.93, 0.12), ("#restart", 1.4, 0.5)], pad=0)

    page.click("#body1 .badge")
    for _ in range(3):
        page.click("#xray-next")
    shoot(page, "xray", "#xray", "#xray", [
        (".dots", 1.07, 0.5), (".page .kept", 0.3, 0.5), (".page .crumbs", 6.4, 0.5), ("#xray-next", 1.3, 0.5)], pad=0)
    page.click("#xray-close")

    page.click('[data-do="close"]')
    page.click('nav a[href="#bench"]')
    page.select_option("#examples", "0")
    shoot(page, "bench", "#bench .split", "#steps tr:nth-child(9)", [
        ('[data-for="attack"]', 0.75, 0.5), ("#extras summary", 0.95, 0.5), ("#examples", 0.8, 0.5),
        ("#answer", 0.55, 0.6), ('[data-view="luck"]', 1.3, 0.5), ("#bits", -1.3, 0.5), ("#steps tr:nth-child(9) .lost", 1.15, 0.6)], below=2)

    page.select_option("#examples", "3")
    page.click('[data-view="chart"]')
    page.check("#near")
    shoot(page, "chart", "#answer", "#view-chart .row", [
        ("#axis", 1.17, 0.5), ("#near", -1.2, 0.5), ("#chart .dot", -1.2, -0.6), ("#less", -0.2, 0.5)], below=0)

    page.select_option("#examples", "0")
    page.click('nav a[href="#chip"]')
    page.click('[data-op="3"]')
    for _ in range(18):
        page.click("#forward")
    shoot(page, "chip", "#ops", "#registers", [
        ('[data-op="4"]', 0.5, -0.5), ("#now", 0.96, 0.1), ('[data-guess="0"]', 1.08, -0.1),
        ("#play", 1.3, 0.5), ("#registers div:nth-child(1) .reg", 1.07, 0.5)])

    page.click('nav a[href="#race"]')
    page.click('[data-jobs="1000"]')
    page.click("#go")
    page.wait_for_function("document.querySelector('#race-says').textContent.includes('times quicker')")
    shoot(page, "race", "#race .row", "#race-says", [
        ("#jobs", 0.8, 0.5), ("#go", 1.35, 0.5), ("#lanes .lane:nth-child(2) .gauge", 0.5, 0.5), ("#race-says", 0.97, 0.12)], below=0)

    page.click('nav a[href="#layouts"]')
    shoot(page, "layouts", ".desk", ".desk", [
        ("#little", 0.5, 0.5), ("#zoom", 0.6, 0.5), ("#facts", 1.08, 0.06)])
    browser.close()

(ROOT / "docs/screenshot.png").write_bytes((FIGURES / "battle.png").read_bytes())  # for the README
(FIGURES / "places.json").write_text(json.dumps(places, indent=1) + "\n", encoding="utf-8")
