# /// script
# requires-python = ">=3.12,<3.13"
# dependencies = ["markdown-it-py==4.0.0", "mdurl==0.1.2"]
# ///
"""Render the Markdown guide and its checked-in gallery without a Keycloak run."""

import argparse
import base64
import html
import re
import sys
from pathlib import Path

from markdown_it import MarkdownIt
from markdown_it.token import Token

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "README.html"
SHOT = re.compile(r"docs/gallery/[\w-]+-(light|dark)-[\w-]+\.webp")
HELP = """\
Install the hooks once per clone (skip the first line if pre-commit is installed):
  uv tool install pre-commit
  pre-commit install
Regenerate the guide, review the result and retry your commit:
  uv run --script scripts/readme.py
  git add README.html
"""


def embed_shots(tokens: list[Token]) -> None:
    for token in tokens:
        if token.type != "link_open":
            continue
        path = str(token.attrGet("href"))
        if not path.startswith("docs/gallery/"):
            continue
        if not (match := SHOT.fullmatch(path)):
            raise ValueError(
                f"Expected docs/gallery/<theme>-<light|dark>-<page>.webp, got {path}"
            )
        image = (ROOT / path).read_bytes()
        if image[:4] != b"RIFF" or image[8:12] != b"WEBP":
            raise ValueError(f"{path} is not a WebP screenshot")
        token.attrSet("data-scheme", match[1])
        token.attrSet(
            "href", "data:image/webp;base64," + base64.b64encode(image).decode("ascii")
        )


def render() -> bytes:
    md = MarkdownIt("commonmark", {"html": False}).enable(["table", "strikethrough"])
    tokens = md.parse((ROOT / "README.md").read_text(encoding="utf-8"))
    links: list[str] = []
    anchors: set[str] = set()
    title = "README"
    for index, token in enumerate(tokens):
        if token.type == "inline":
            embed_shots(token.children or [])
        if token.type != "heading_open":
            continue
        label = "".join(
            part.content
            for part in tokens[index + 1].children or []
            if part.type in {"text", "code_inline"}
        )
        # GitHub removes punctuation before replacing spaces, e.g. Release / CI.
        base = re.sub(r"[^\w -]", "", label.lower()).replace(" ", "-")
        anchor = base
        suffix = 0
        while anchor in anchors:
            suffix += 1
            anchor = f"{base}-{suffix}"
        anchors.add(anchor)
        token.attrSet("id", anchor)
        if token.tag == "h1":
            title = html.escape(label)
        elif token.tag in {"h2", "h3"}:
            links.append(
                f'<a class="{token.tag}" href="#{anchor}">{html.escape(label)}</a>'
            )

    body = md.renderer.render(tokens, md.options, {})
    template = Path(__file__).with_suffix(".html").read_text(encoding="utf-8")
    page = template.replace("{{title}}", title).replace(
        "{{contents}}", "\n".join(links)
    )
    logo = (ROOT / "themes/freva/login/resources/img/freva.png").read_bytes()
    page = page.replace("{{logo}}", base64.b64encode(logo).decode("ascii"))
    return page.replace("{{markdown}}", body).encode("utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check",
        action="store_true",
        help="Fail on missing or stale HTML without writing it.",
    )
    args = parser.parse_args()
    try:
        expected = render()
        if OUTPUT.is_file() and OUTPUT.read_bytes() == expected:
            print("README.html is up to date.")
            return 0
        if args.check:
            print("README.html is missing or out of date.\n" + HELP, file=sys.stderr)
            return 1
        OUTPUT.write_bytes(expected)
    except (OSError, ValueError) as error:
        print(f"Could not generate README.html: {error}\n{HELP}", file=sys.stderr)
        return 1
    print(
        "Updated README.html. Review it and run 'git add README.html' before committing."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
