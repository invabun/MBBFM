"""Compare the public sitemap before a Pages release, then notify IndexNow."""

import json
import os
import re
import sys
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

HOST = "mbbfm.live"
ORIGIN = "https://" + HOST
ENDPOINT = "https://api.indexnow.org/indexnow"
NS = "{http://www.sitemaps.org/schemas/sitemap/0.9}"


def sitemap(xml):
    entries = {}
    for page in ET.fromstring(xml).findall(NS + "url"):
        url = page.findtext(NS + "loc", "")
        if not url.startswith(ORIGIN + "/") or url in entries or "?" in url or "#" in url:
            raise ValueError("Unexpected or duplicate sitemap URL")
        entries[url] = page.findtext(NS + "lastmod")
    if ORIGIN + "/" not in entries:
        raise ValueError("Missing homepage")
    return entries


def fetch(path):
    with urlopen(ORIGIN + path, timeout=15) as response:
        if response.geturl() != ORIGIN + path:
            raise ValueError("Unexpected redirect")
        return response.read()


def prepare(key):
    build = Path("_site")
    # The public proof belongs only in the deployed artifact, never in Git.
    (build / (key + ".txt")).write_text(key, encoding="ascii")
    current = sitemap((build / "sitemap.xml").read_bytes())
    previous = sitemap(fetch("/sitemap.xml"))
    changed = {url: stamp for url, stamp in current.items()
               if url not in previous or (stamp and stamp != previous[url])}
    print(f"{len(changed)} new or updated public URLs")
    if changed:
        with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
            print("urls=" + json.dumps(changed, separators=(",", ":")), file=output)


def submit(key):
    changed = json.loads(os.environ["CHANGED_URLS"])
    if not changed:
        return
    # Edge caches can still serve the previous sitemap just after deployment.
    for attempt in range(5):
        try:
            live = sitemap(fetch(f"/sitemap.xml?release={os.environ['GITHUB_SHA']}-{attempt}"))
            if (all(url in live and live[url] == stamp for url, stamp in changed.items())
                    and fetch("/" + key + ".txt").strip() == key.encode("ascii")):
                break
        except (URLError, TimeoutError, ValueError, ET.ParseError):
            pass
        if attempt < 4:
            time.sleep(8)
    else:
        raise ValueError("Live sitemap or ownership proof did not match this build")

    payload = {"host": HOST, "key": key, "urlList": sorted(changed)}
    req = Request(ENDPOINT, data=json.dumps(payload).encode("utf-8"),
                  headers={"Content-Type": "application/json; charset=utf-8"})
    with urlopen(req, timeout=25) as response:
        if response.status not in (200, 202):
            raise ValueError("Unexpected IndexNow response")
        result = "received" if response.status == 200 else "received, key validation pending"
        print(f"IndexNow HTTP {response.status}: {len(changed)} URLs {result}")
        print(*sorted(changed), sep="\n")


if __name__ == "__main__":
    proof = os.environ.get("INDEXNOW_KEY", "")
    if not re.fullmatch(r"[a-zA-Z0-9-]{8,128}", proof):
        sys.exit("::warning::IndexNow not configured. Skipping notification.")
    try:
        {"prepare": prepare, "submit": submit}[sys.argv[1]](proof)
    except HTTPError as exc:
        sys.exit(f"::warning::IndexNow {sys.argv[1]} stopped (HTTP {exc.code}).")
    except (URLError, TimeoutError, ValueError, ET.ParseError) as exc:
        sys.exit(f"::warning::IndexNow {sys.argv[1]} stopped ({type(exc).__name__}).")
