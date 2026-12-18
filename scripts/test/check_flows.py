"""Repeatable browser checks for the disposable test realms. No admin access needed."""

import base64
import hashlib
import os
import re
import secrets
import sys
from pathlib import Path
from typing import Literal
from urllib.parse import urljoin, urlsplit

from playwright.sync_api import Browser, Page, expect, sync_playwright

KC_URL = os.environ.get("KC_URL", "http://localhost:8080").rstrip("/")
SHOTS = Path(os.environ.get("SCREENSHOT_DIR", "test-screenshots"))
CLIENT = "theme-test"
EMAIL = "test@example.org"
Scheme = Literal["light", "dark"]
SCHEMES: tuple[Scheme, ...] = ("light", "dark")


def field(data: dict[str, object], key: str) -> str:
    value = data.get(key)
    if not isinstance(value, str) or not value:
        raise AssertionError(f"Missing or invalid OIDC response field {key}")
    return value


def sign_in(page: Page) -> None:
    page.locator("#username").fill(EMAIL)
    page.locator("#password").fill("test")
    page.locator("#rememberMe").check()
    page.locator("#kc-form-login [type=submit]").click()


def confirm_logout(page: Page, issuer: str) -> None:
    """Confirm logout, then check a protected URL in the same browser."""
    page.locator("#kc-logout").click()
    page.wait_for_load_state("networkidle")
    page.goto(f"{issuer}/account/")
    expect(page.locator("#kc-form-login")).to_be_visible(timeout=15_000)


def check_links(page: Page, issuer: str, prefix: str) -> None:
    """Check that the test realm keeps account recovery and sign-up local."""
    for name, link, form in (
        ("reset", ".forgot-password", "#kc-reset-password-form"),
        ("register", ".register-link a", "#kc-register-form"),
    ):
        page.goto(f"{issuer}/account/")
        href = page.locator(link).get_attribute("href")
        if not href or not urljoin(page.url, href).startswith(f"{issuer}/login-actions/"):
            raise AssertionError(f"{link} leaves the test realm")
        page.locator(link).click()
        expect(page.locator(form)).to_be_visible()
        expect(page.locator(".logo img")).to_be_visible()
        page.screenshot(path=SHOTS / f"{prefix}-{name}.png", full_page=True)
        if name == "reset":
            page.locator("#username").fill("dkrz-reset-test@example.com")
            page.locator(f"{form} [type=submit]").click()
            expect(page.get_by_role("status")).to_be_visible()


def device_grant(page: Page, issuer: str, prefix: str, approve: bool) -> None:
    """Use the code entry screen for denial and the complete URL for approval."""
    oidc = f"{issuer}/protocol/openid-connect"
    # Chromium resolves *.localhost internally. Playwright's API client uses
    # the OS resolver, so connect to Caddy on loopback with the original Host.
    endpoint = urlsplit(oidc)
    headers: dict[str, str] = {}
    if endpoint.scheme == "http" and endpoint.hostname == "kc.localhost" and endpoint.port:
        headers["Host"] = endpoint.netloc
        oidc = f"http://127.0.0.1:{endpoint.port}{endpoint.path}"
    verifier = secrets.token_urlsafe(48)
    digest = hashlib.sha256(verifier.encode("ascii")).digest()
    challenge = base64.urlsafe_b64encode(digest).decode("ascii").rstrip("=")
    start = page.request.post(
        f"{oidc}/auth/device",
        headers=headers,
        form={
            "client_id": CLIENT,
            "scope": "openid profile email",
            "code_challenge": challenge,
            "code_challenge_method": "S256",
        },
    )
    if not start.ok:
        raise AssertionError(f"Device authorization failed (HTTP {start.status})")
    grant: dict[str, object] = start.json()
    uri = field(grant, "verification_uri_complete" if approve else "verification_uri")
    if not uri.startswith(f"{issuer}/"):
        raise AssertionError("Unexpected device verification URL")
    page.goto(uri)
    if not approve:
        code = page.locator("#device-user-code")
        expect(code).to_be_visible()
        page.screenshot(path=SHOTS / f"{prefix}-device.png")
        submit = page.locator("#kc-user-verify-device-user-code-form [type=submit]")
        code.fill("INVALID")
        submit.click()
        expect(page.locator("#kc-error-message")).to_be_visible()
        code.fill(field(grant, "user_code"))
        submit.click()

    sign_in(page)
    consent = page.locator("#kc-oauth")
    expect(page.locator("#kc-page-title")).to_contain_text(CLIENT)
    expect(page.locator(".logo img")).to_be_visible()
    if approve:
        page.screenshot(path=SHOTS / f"{prefix}-consent.png")
    consent.locator("[name=accept]" if approve else "[name=cancel]").click()
    page.wait_for_url(f"{issuer}/device/status**")
    expect(page.locator(".info-text")).to_be_visible()
    status = "approved" if approve else "denied"
    page.screenshot(path=SHOTS / f"{prefix}-{status}.png")

    # Submit one token request after the decision. Never log the response body.
    token = page.request.post(
        f"{oidc}/token",
        headers=headers,
        form={
            "client_id": CLIENT,
            "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
            "device_code": field(grant, "device_code"),
            "code_verifier": verifier,
        },
    )
    result: dict[str, object] = token.json()
    if not approve:
        if (
            token.status != 400
            or result.get("error") != "access_denied"
            or "access_token" in result
        ):
            raise AssertionError(f"Unexpected rejection response (HTTP {token.status})")
        return
    if not token.ok:
        raise AssertionError(f"Approval did not issue an access token (HTTP {token.status})")
    access_token = field(result, "access_token")
    info = page.request.get(
        f"{oidc}/userinfo", headers={**headers, "Authorization": f"Bearer {access_token}"}
    )
    if not info.ok or info.json().get("email") != EMAIL:
        raise AssertionError("UserInfo did not return the signed-in test user")


def check_flows(browser: Browser, theme: str, scheme: Scheme) -> None:
    issuer = f"{KC_URL}/realms/test-{theme}"
    prefix = f"{theme}-{scheme}"
    for approve in (False, True):
        context = browser.new_context(color_scheme=scheme)
        try:
            page = context.new_page()
            page.set_default_timeout(15_000)
            if not approve:
                check_links(page, issuer, prefix)
                print(f"  ok    [{prefix}] registration and password reset forms")
            device_grant(page, issuer, prefix, approve)
            print(f"  ok    [{prefix}] device {'approval and UserInfo' if approve else 'denial'}")
        finally:
            context.close()


def main(theme: str) -> None:
    if not re.fullmatch(r"[a-zA-Z0-9_-]+", theme):
        raise SystemExit("Expected a test theme name")
    SHOTS.mkdir(parents=True, exist_ok=True)
    issuer = f"{KC_URL}/realms/test-{theme}"
    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        try:
            for scheme in SCHEMES:
                check_flows(browser, theme, scheme)
                page = browser.new_page(color_scheme=scheme)
                page.goto(f"{issuer}/account/")
                expect(page.locator("#kc-form-login")).to_be_visible()
                page.screenshot(path=SHOTS / f"{theme}-{scheme}-login.png")
                sign_in(page)
                expect(page.locator(".pf-v5-c-masthead")).to_be_visible(timeout=30_000)
                page.goto(f"{issuer}/protocol/openid-connect/logout")
                page.screenshot(path=SHOTS / f"{theme}-{scheme}-logout.png")
                confirm_logout(page, issuer)
                page.close()
                print(f"  ok    [{theme}-{scheme}] login, logout and return to login")
        finally:
            browser.close()


if __name__ == "__main__":
    main(sys.argv[1])
