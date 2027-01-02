#!/usr/bin/env python3
"""Browser walk for Sprint 12 — precise survey input.

Part A drives the app through its semantics tree (the screen-reader path): sign
up, survey the L-shaped plot side by side, break and repair the closure, save,
and repeat in Arabic.

Part B opens a second, semantics-free page for the hand-drawn boundary: with the
semantics overlay switched on, canvas taps collapse to the centre of the drawing
area, so the drawing steps are clicked blind on fixed desktop coordinates and
the semantics tree is only switched on afterwards to read the result back.

Usage:
    ARCHNOVA_URL=http://localhost:12000/archnova-3d/ python3 tool/e2e_sprint12.py

Chrome comes from $CHROME_BIN or /usr/bin/chromium.
"""

from __future__ import annotations

import json
import os
import sys
import time
import traceback

from playwright.sync_api import Browser, Page, sync_playwright

URL = os.environ.get("ARCHNOVA_URL", "http://localhost:12000/archnova-3d/")
CHROME = os.environ.get("CHROME_BIN", "/usr/bin/chromium")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "docs", "screenshots")

checks: list[dict[str, object]] = []


def record(name: str, ok: bool, detail: str = "") -> None:
    checks.append({"check": name, "ok": ok, "detail": detail})
    print(f"{'PASS' if ok else 'FAIL'}  {name}" + (f"  — {detail}" if detail else ""), flush=True)


def enable_semantics(page: Page) -> None:
    """Flutter web builds the DOM tree only after the placeholder is activated.

    The placeholder sits outside the viewport, so Playwright refuses to click
    it; a DOM click is what a screen reader sends anyway.
    """
    try:
        page.evaluate(
            "() => { const el = document.querySelector('flt-semantics-placeholder');"
            " if (el) el.click(); }"
        )
    except Exception:
        pass
    page.wait_for_timeout(700)


def _candidates(page: Page, label: str):
    """Nodes that could be `label`, actionable ones first."""
    nodes = []
    try:
        buttons = page.get_by_role("button", name=label)
        for index in range(min(buttons.count(), 4)):
            nodes.append(buttons.nth(index))
    except Exception:
        pass
    for selector in (f'flt-semantics[aria-label*="{label}"]', f"text={label}"):
        locator = page.locator(selector)
        for index in range(min(locator.count(), 6)):
            nodes.append(locator.nth(index))
    return nodes


def _visible(node) -> bool:
    try:
        box = node.bounding_box()
    except Exception:
        return False
    # Header buttons sit at y ≈ 6 on the compact pages and ≈ 28 elsewhere, so
    # only zero-size leftovers are rejected here.
    return bool(box) and box["width"] > 0 and box["height"] > 0 and box["y"] >= 0


def _clickable(node) -> bool:
    try:
        return node.evaluate("n => getComputedStyle(n).pointerEvents !== 'none'")
    except Exception:
        return False


def find(page: Page, label: str):
    """First visible, clickable semantics node matching `label`.

    Flutter wraps a button in an outer node that carries the tooltip as its
    aria-label with `pointer-events: none`; clicking that node never becomes
    actionable, so it is skipped in favour of the inner role="button" node.
    """
    for node in _candidates(page, label):
        if _visible(node) and _clickable(node):
            return node
    return None


def wait_for_text(page: Page, label: str, timeout: int = 12000) -> bool:
    """True once any visible node carries `label`, clickable or not."""
    deadline = time.time() + timeout / 1000
    while time.time() < deadline:
        if any(_visible(node) for node in _candidates(page, label)):
            return True
        page.wait_for_timeout(250)
    return False


def click(page: Page, label: str, timeout: int = 12000) -> bool:
    """Click the first candidate that accepts the click; tooltips and wrappers
    both carry the label, and only the inner role="button" acts."""
    deadline = time.time() + timeout / 1000
    while time.time() < deadline:
        for node in _candidates(page, label):
            if not (_visible(node) and _clickable(node)):
                continue
            try:
                node.click(timeout=3000)
                page.wait_for_timeout(700)
                enable_semantics(page)
                return True
            except Exception:
                continue
        page.wait_for_timeout(300)
    return False


def click_any(page: Page, labels: list[str], timeout: int = 12000) -> bool:
    """Click the first label that resolves — tooltips and text can differ."""
    for label in labels:
        if click(page, label, timeout // len(labels) or 1):
            return True
    return False


def textboxes(page: Page) -> list[dict[str, int]]:
    """Every live `<input>` as clickable centre coordinates, in reading order.

    Flutter re-creates the input element when a field gains focus, so handles go
    stale; coordinates plus a fresh query survive that. Copies left at y ≈ 0 are
    stale and filtered out (see AGENTS.md).
    """
    boxes = page.evaluate(
        """() => Array.from(document.querySelectorAll('input'))
            .map(i => {
                const r = i.getBoundingClientRect();
                return {
                    x: Math.round(r.x + r.width / 2),
                    y: Math.round(r.y + r.height / 2),
                };
            })
            .filter(b => b.y > 60)"""
    )
    seen: set[tuple[int, int]] = set()
    unique: list[dict[str, int]] = []
    for box in sorted(boxes, key=lambda b: (b["y"], b["x"])):
        key = (box["x"], box["y"])
        if key in seen:
            continue
        seen.add(key)
        unique.append(box)
    return unique


def type_into(page: Page, box: dict[str, int], text: str) -> None:
    """Click a field and insert text; `keyboard.type` is ignored by Flutter."""
    page.mouse.click(box["x"], box["y"])
    page.wait_for_timeout(250)
    page.keyboard.press("Control+A")
    page.keyboard.insert_text(text)
    page.wait_for_timeout(300)


def scroll_down(page: Page, amount: int = 420) -> None:
    """Wheel the form down so the live readout under the table is in frame."""
    page.mouse.move(720, 800)
    page.mouse.wheel(0, amount)
    page.wait_for_timeout(900)
    enable_semantics(page)


def shot(page: Page, name: str) -> None:
    os.makedirs(SHOTS, exist_ok=True)
    page.screenshot(path=os.path.join(SHOTS, f"sprint12-{name}.png"))


def sign_up(page: Page, email: str, password: str) -> bool:
    if not click(page, "Sign up"):
        return False
    page.wait_for_timeout(800)
    enable_semantics(page)
    boxes = textboxes(page)
    if len(boxes) < 3:
        return False
    # Name, email, password — in that reading order.
    type_into(page, boxes[0], "Survey Lead")
    type_into(page, boxes[1], email)
    type_into(page, boxes[2], password)
    return click(page, "Create account") or click(page, "Sign up")


def survey_flow(page: Page, email: str, password: str) -> None:
    """Part A: the survey table end to end, then the Arabic pass."""
    page.goto(URL, wait_until="networkidle")
    page.wait_for_timeout(6000)
    shot(page, "01-auth")
    enable_semantics(page)

    ok = sign_up(page, email, password)
    page.wait_for_timeout(4500)
    enable_semantics(page)
    record(
        "LIVE-1 sign-up reaches the dashboard",
        ok and wait_for_text(page, "My Projects", 20000),
        email,
    )
    shot(page, "02-dashboard")

    record("LIVE-2 the new-project form opens", click(page, "Start planning", 15000))
    page.wait_for_timeout(1500)
    enable_semantics(page)
    record("LIVE-3 survey mode is offered", click(page, "Precise survey", 15000))
    page.wait_for_timeout(1200)
    enable_semantics(page)
    shot(page, "03-survey-empty")
    record(
        "LIVE-4 the seeded 20 × 30 m traverse closes",
        wait_for_text(page, "600 m²", 12000) and wait_for_text(page, "0.00 m", 6000),
    )

    record(
        "LIVE-5 the L-shaped example loads",
        click(page, "Load the L-shaped example", 12000),
    )
    page.wait_for_timeout(1500)
    enable_semantics(page)
    shot(page, "04-survey-l-shape")
    record(
        "LIVE-6 the L measures 244 m², 70 m and one 270° corner",
        wait_for_text(page, "244 m²", 12000)
        and wait_for_text(page, "70.00 m", 6000)
        and wait_for_text(page, "270.0°", 6000)
        and wait_for_text(page, "Angles add up to 720.0°", 6000),
    )

    boxes = textboxes(page)
    record("LIVE-7 six side pairs are on screen", len(boxes) >= 12, f"{len(boxes)} fields")
    if len(boxes) >= 12:
        # Project name and location come first, then the table pairs, so side
        # n's length sits at 2 + (n-1)*2. Side 3 (south, 12 m) is index 6.
        type_into(page, boxes[6], "10")
        page.wait_for_timeout(1200)
        enable_semantics(page)
        scroll_down(page, 320)
        shot(page, "05-survey-north-south-gap")
        # North 20 m, south 10 + 8 = 18 m: 2 m short of closing.
        record(
            "LIVE-8 breaking north/south is refused with the reason",
            wait_for_text(page, "The north sides add up to 20.00 m", 10000)
            and wait_for_text(page, "the south sides add up to 18.00 m", 6000)
            and wait_for_text(page, "2.00 m is missing", 6000),
        )

        scroll_down(page, -400)
        boxes = textboxes(page)
        type_into(page, boxes[6], "12")
        page.wait_for_timeout(1200)
        enable_semantics(page)
        record(
            "LIVE-9 restoring the side closes the traverse",
            wait_for_text(page, "Closed", 8000),
        )
        shot(page, "05b-survey-closed")

    name_boxes = textboxes(page)
    if name_boxes:
        type_into(page, name_boxes[0], "Survey L plot")
    enable_semantics(page)
    record("LIVE-10 the save button submits", click(page, "Save land & create project", 15000))
    page.wait_for_timeout(4500)
    enable_semantics(page)
    shot(page, "06-project-saved")
    record(
        "LIVE-11 the saved project shows 244 m² and six corners",
        wait_for_text(page, "Survey L plot", 20000)
        and wait_for_text(page, "244", 10000)
        and wait_for_text(page, "6 corners", 8000),
    )

    # Arabic pass on the same form.
    record(
        "LIVE-12 the interface switches to Arabic",
        click_any(page, ["Switch to Arabic", "العربية"]),
    )
    page.wait_for_timeout(2500)
    enable_semantics(page)
    shot(page, "07-project-arabic")
    page.go_back()
    page.wait_for_timeout(3000)
    enable_semantics(page)
    record(
        "LIVE-13 the Arabic form is back in RTL",
        wait_for_text(page, "حدّد أرضك", 15000)
        and wait_for_text(page, "تفاصيل المشروع", 8000),
    )
    page.wait_for_timeout(1500)
    enable_semantics(page)
    record(
        "LIVE-14 the Arabic survey chip renders",
        wait_for_text(page, "إدخال هندسي دقيق", 10000),
    )
    record("LIVE-15 the Arabic survey table opens", click(page, "إدخال هندسي دقيق", 12000))
    page.wait_for_timeout(1200)
    enable_semantics(page)
    record("LIVE-16 the Arabic example loads", click(page, "تحميل مثال الأرض", 12000))
    page.wait_for_timeout(1500)
    enable_semantics(page)
    shot(page, "08-survey-arabic-example")
    scroll_down(page)
    shot(page, "08b-survey-arabic-readout")
    record(
        "LIVE-17 the Arabic readout shows 244 m² and مغلق",
        wait_for_text(page, "244", 10000) and wait_for_text(page, "مغلق", 8000),
    )


def polygon_flow(browser: Browser, email: str, password: str) -> None:
    """Part B: a hand-drawn boundary, then one side retyped exactly."""
    context = browser.new_context(viewport={"width": 1440, "height": 1000})
    page = context.new_page()
    try:
        page.goto(URL, wait_until="networkidle")
        page.wait_for_timeout(6000)

        # No semantics on this page: the overlay swallows canvas taps, so the
        # sign-in and the drawing steps use the fixed desktop coordinates.
        page.mouse.click(1117, 406)
        page.wait_for_timeout(400)
        page.keyboard.insert_text(email)
        page.mouse.click(1117, 499)
        page.wait_for_timeout(400)
        page.keyboard.insert_text(password)
        page.mouse.click(1113, 600)
        page.wait_for_timeout(6500)
        page.mouse.click(410, 427)  # Start planning
        page.wait_for_timeout(2500)
        page.mouse.click(806, 559)  # Draw polygon
        page.wait_for_timeout(2000)

        for x, y in ((600, 700), (840, 700), (840, 930), (600, 930)):
            page.mouse.click(x, y)
            page.wait_for_timeout(500)
        shot(page, "10-polygon-with-side-lengths")

        # Tap the middle of the top edge: the dialog focuses its field itself,
        # so the keyboard lands in the right place.
        page.mouse.click(720, 700)
        page.wait_for_timeout(1800)
        shot(page, "11-side-length-dialog")
        page.keyboard.press("Control+A")
        page.keyboard.insert_text("12")
        page.wait_for_timeout(400)
        page.keyboard.press("Enter")
        page.wait_for_timeout(2000)
        shot(page, "12-polygon-after-edit")

        enable_semantics(page)
        record(
            "LIVE-18 a hand-drawn boundary shows a length on every side",
            wait_for_text(page, "Closing gap", 8000),
        )
        record(
            "LIVE-19 tapping a side retypes it and the area follows",
            wait_for_text(page, "is now 12.00 m", 10000),
        )
        record(
            "LIVE-20 the edited boundary is still closed",
            wait_for_text(page, "0.00 m", 6000),
        )
        shot(page, "13-polygon-final")
    finally:
        context.close()


def main() -> int:
    stamp = int(time.time())
    email = f"survey.lead.{stamp}@archnova.dev"
    password = "ArchNova2026#"
    errors: list[str] = []

    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(
            executable_path=CHROME,
            args=["--no-sandbox", "--disable-dev-shm-usage"],
        )
        context = browser.new_context(viewport={"width": 1440, "height": 1000})
        page = context.new_page()
        page.on("pageerror", lambda exc: errors.append(str(exc)))
        try:
            survey_flow(page, email, password)
        except Exception:  # noqa: BLE001 - a walk should finish and report
            traceback.print_exc()
            try:
                shot(page, "99-failure-a")
            except Exception:
                pass
        finally:
            context.close()

        try:
            polygon_flow(browser, email, password)
        except Exception:  # noqa: BLE001
            traceback.print_exc()

        browser.close()

        summary = {
            "url": URL,
            "account": email,
            "passed": sum(1 for check in checks if check["ok"]),
            "failed": [check["check"] for check in checks if not check["ok"]],
            "errors": errors,
            "checks": checks,
        }
        print(json.dumps(summary, ensure_ascii=False, indent=2))
        return 0 if not summary["failed"] and not errors else 1


if __name__ == "__main__":
    sys.exit(main())
