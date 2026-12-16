"""Resolve local links as served, including directory indexes and subpaths."""

import sys
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import quote, unquote, urljoin, urlsplit


class Links(HTMLParser):
    def __init__(self):
        super().__init__()
        self.urls = []
        self.base_href = None

    def handle_starttag(self, tag, attrs):
        for name, value in attrs:
            if tag == "base" and name == "href":
                if self.base_href is None:
                    self.base_href = value or ""
                continue
            if name in ("href", "src", "poster", "action") and value:
                self.urls.append(value)


def check(root, base):
    errors = []
    for page in sorted(root.rglob("*.html")):
        relative = page.relative_to(root).as_posix()
        location = f"{base}/{quote(relative)}"
        parser = Links()
        parser.feed(page.read_text(encoding="utf-8"))
        parser.close()
        document_base = urljoin(location, parser.base_href or "")
        for url in parser.urls:
            link = urlsplit(urljoin(document_base, url))
            if link.scheme or link.netloc:
                continue
            path = unquote(link.path)
            if ".." in path.split("/") or not (path == base or path.startswith(base + "/")):
                errors.append(f"link outside {base or '/'}: {relative} -> {url}")
                continue
            target = root / path[len(base):].lstrip("/")
            if path.endswith("/") or target.is_dir():
                target /= "index.html"
            if not target.is_file():
                errors.append(f"broken link: {relative} -> {url}")
    if errors:
        sys.exit("\n".join(errors))


if __name__ == "__main__":
    check(Path(sys.argv[1]), sys.argv[2])
