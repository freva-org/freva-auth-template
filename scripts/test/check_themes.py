"""Check that every theme in themes/ loads and renders in a real Keycloak.

Expects the realms from setup-realms.sh (one "test-<theme>" realm per
theme, user test@example.org/test). For each theme, in light and dark mode:

- the login page is served from that theme (not a fallback),
- the page title is the theme's brandTitle,
- the passkey button and the account/passkey links are present,
- a wrong password followed by the right one still logs in,
- the account console loads with the theme's styles,
- profile and password forms render and submit at first login,
- registration and reset links, device approval and denial work,
- confirming logout ends the browser session,
- no JavaScript errors occur.

Screenshots go to SCREENSHOT_DIR (default: test-screenshots/).

    KC_URL=http://localhost:8080 python scripts/test/check_themes.py
"""

import os
import re
import sys
from pathlib import Path
from typing import Literal

from playwright.sync_api import Browser, Page, expect, sync_playwright

from check_flows import SCHEMES, check_flows, confirm_logout

REPO = Path(__file__).resolve().parents[2]
KC_URL = os.environ.get("KC_URL", "http://localhost:8080").rstrip("/")
SHOTS = Path(os.environ.get("SCREENSHOT_DIR", "test-screenshots"))

# Warnings Keycloak's own pages produce in a headless browser; not ours.
IGNORED_CONSOLE = (
    "allow-scripts and allow-same-origin",
    "Failed to load resource",  # e.g. favicon probes of the account SPA
)


def read_properties(path: Path) -> dict:
    props = {}
    if path.is_file():
        for line in path.read_text().splitlines():
            m = re.match(r"\s*([^#!\s][^=]*?)\s*=\s*(.*)$", line)
            if m:
                props[m.group(1)] = m.group(2).strip()
    return props


def theme_properties(theme: str, kind: str) -> dict:
    """theme.properties of a theme, merged with its parents from themes/."""
    chain, name = [], theme
    while name and (REPO / "themes" / name / kind).is_dir():
        props = read_properties(REPO / "themes" / name / kind / "theme.properties")
        chain.append(props)
        name = props.get("parent")
    merged = {}
    for props in reversed(chain):
        merged.update(props)
    return merged


class Failures(list):
    def check(self, ok: bool, msg: str) -> None:
        print(("  ok    " if ok else "  FAIL  ") + msg)
        if not ok:
            self.append(msg)


def theme_paths(page: Page, kind: str) -> set:
    """Theme names in the resource URLs the page loaded, e.g. /login/freva/."""
    urls = page.eval_on_selector_all(
        "link[href], script[src], img[src], source[srcset]",
        "els => els.map(e => e.href || e.src || e.srcset || '')",
    )
    return {m for u in urls for m in re.findall(rf"/{kind}/([a-z0-9._-]+)/", u)}


def check_first_login(
    browser: Browser, theme: str, scheme: Literal["light", "dark"]
) -> None:
    """Check both account setup cards on desktop and submit them on mobile."""
    realm = f"test-{theme}"
    context = browser.new_context(
        viewport={"width": 1400, "height": 850}, color_scheme=scheme, is_mobile=True
    )
    try:
        page = context.new_page()
        page.goto(f"{KC_URL}/realms/{realm}/account/")
        page.fill("#username", f"first-{scheme}@example.org")
        page.fill("#password", "initial-test")
        page.locator("#kc-form-login [type=submit]").click()
        # Keycloak may request these actions in either order.
        forms = {
            "profile": "#kc-update-profile-form",
            "password": "#kc-passwd-update-form",
        }
        branded = bool(theme_properties(theme, "login").get("brandLogo"))
        while forms:
            page.set_viewport_size({"width": 1400, "height": 850})
            page.wait_for_selector(", ".join(forms.values()), timeout=15_000)
            step = next(k for k, selector in forms.items() if page.is_visible(selector))
            form = page.locator(forms.pop(step))
            if branded:
                expect(page.locator(".logo img")).to_be_visible()
                expect(page.locator(".image-container")).to_have_count(0)
            page.screenshot(path=SHOTS / f"{theme}-{scheme}-{step}.png", full_page=True)
            page.set_viewport_size({"width": 375, "height": 520})
            if page.evaluate("document.documentElement.scrollWidth > innerWidth"):
                raise AssertionError(f"{step} form overflows on mobile")
            if step == "profile":
                form.locator('[type="submit"]').first.click()
                continue
            for name in ("password-new", "password-confirm"):
                if branded:
                    toggle = form.locator(f'[data-password-toggle][aria-controls="{name}"]')
                    box = toggle.bounding_box()
                    if box is None or min(box["width"], box["height"]) < 40:
                        raise AssertionError(f"{name} visibility control is too small")
                    toggle.click()
                    expect(form.locator(f"#{name}")).to_have_attribute("type", "text")
                    toggle.click()
                    expect(form.locator(f"#{name}")).to_have_attribute("type", "password")
                form.locator(f"[name={name}]").fill("replacement-test")
            form.locator("[name=login]").click()
        page.wait_for_selector(".pf-v5-c-page__sidebar, .pf-v5-c-masthead", timeout=30_000)
    finally:
        context.close()


def check_theme(
    browser: Browser, theme: str, scheme: Literal["light", "dark"], fails: Failures
) -> None:
    realm = f"test-{theme}"
    login_props = theme_properties(theme, "login")
    errors = []
    context = browser.new_context(
        viewport={"width": 1400, "height": 850}, color_scheme=scheme
    )
    page = context.new_page()
    page.on("pageerror", lambda e: errors.append(f"pageerror: {e}"))
    page.on(
        "console",
        lambda m: errors.append(f"console: {m.text}")
        if m.type == "error" and not any(s in m.text for s in IGNORED_CONSOLE)
        else None,
    )
    tag = f"[{theme}/{scheme}]"

    # Login page
    page.goto(f"{KC_URL}/realms/{realm}/account/")
    try:
        page.wait_for_selector("#kc-form-login", timeout=30_000)
    except Exception:
        page.screenshot(path=SHOTS / f"{theme}-{scheme}-login-FAILED.png")
        context.close()
        raise
    page.wait_for_timeout(1000)
    page.screenshot(path=SHOTS / f"{theme}-{scheme}-login.png")
    if login_props:
        fails.check(
            theme in theme_paths(page, "login"),
            f"{tag} login page served from theme '{theme}'",
        )
        expected = login_props.get("brandTitle")
        if expected:
            title = page.inner_text("h1").strip()
            fails.check(title == expected, f"{tag} title '{title}' == '{expected}'")
        fails.check(
            page.locator("#authenticateWebAuthnButton").count() == 1,
            f"{tag} passkey button present",
        )
        fails.check(
            page.locator("a[href*='/account/account-security/signing-in']").count() == 1,
            f"{tag} passkey setup link present",
        )

    # Wrong password first: the form must keep sending the username, or
    # the next attempt fails with user_not_found even with the right password
    page.fill("#username", "test@example.org")
    page.fill("#password", "wrong-password")
    page.click("button[type=submit], input[type=submit]")
    page.wait_for_selector("#kc-form-login", timeout=30_000)
    if login_props:
        fails.check(
            page.locator("input[name=username]").count() == 1,
            f"{tag} username field still submitted after a wrong password",
        )
    if page.locator("input[name=username]").count() and not page.input_value("input[name=username]"):
        page.fill("input[name=username]", "test@example.org")

    # Account console (second attempt, correct password)
    page.fill("#password", "test")
    page.click("button[type=submit], input[type=submit]")
    page.wait_for_load_state("networkidle")
    page.wait_for_selector(".pf-v5-c-page__sidebar, .pf-v5-c-masthead", timeout=30_000)
    page.wait_for_timeout(1500)
    page.screenshot(path=SHOTS / f"{theme}-{scheme}-account.png")
    if (REPO / "themes" / theme / "account").is_dir():
        fails.check(
            theme in theme_paths(page, "account"),
            f"{tag} account console served from theme '{theme}'",
        )
        dark = "pf-v5-theme-dark" in (page.get_attribute("html", "class") or "")
        fails.check(dark == (scheme == "dark"), f"{tag} account dark mode = {dark}")

    # Logout page
    page.goto(f"{KC_URL}/realms/{realm}/protocol/openid-connect/logout")
    page.wait_for_load_state("networkidle")
    page.screenshot(path=SHOTS / f"{theme}-{scheme}-logout.png")
    if login_props:
        fails.check(
            theme in theme_paths(page, "login"),
            f"{tag} logout page served from theme '{theme}'",
        )

    confirm_logout(page, f"{KC_URL}/realms/{realm}")
    print(f"  ok    {tag} logout returned to login")
    fails.check(not errors, f"{tag} no JavaScript errors" + (f": {errors}" if errors else ""))
    context.close()

    check_flows(browser, theme, scheme)
    check_first_login(browser, theme, scheme)
    print(f"  ok    {tag} first-login profile and password changes")


def main() -> int:
    SHOTS.mkdir(parents=True, exist_ok=True)
    themes = sorted(p.name for p in (REPO / "themes").iterdir() if p.is_dir())
    fails = Failures()
    with sync_playwright() as p:
        browser = p.chromium.launch()
        for theme in themes:
            for scheme in SCHEMES:
                print(f"{theme} ({scheme})")
                try:
                    check_theme(browser, theme, scheme, fails)
                except Exception as exc:  # broken page: report, keep going
                    fails.check(False, f"[{theme}/{scheme}] page did not load: "
                                f"{type(exc).__name__}: {str(exc).splitlines()[0]}")
        browser.close()
    print(f"\n{len(fails)} failure(s), screenshots in {SHOTS}/")
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
