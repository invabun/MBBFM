"""Refresh MBBFM's recent public uploads without deleting older archive entries.

Run with Python 3.9+. Only published feed entries for the channel below are
eligible. Review the diff before publishing. No API key or account is needed.
"""
import argparse
from datetime import datetime, timedelta, timezone
import json
from pathlib import Path
import re
import urllib.request
import xml.etree.ElementTree as ET

CHANNEL_ID = "UC4bgvCbUSHs3p-SNLjZL9mQ"
FEED_URL = "https://www.youtube.com/feeds/videos.xml?channel_id=" + CHANNEL_ID
OUT = Path(__file__).resolve().parents[1] / "_data" / "youtube.yml"
LOCAL = timezone(timedelta(hours=8))
VIDEO_ID = re.compile(r"^[A-Za-z0-9_-]{11}$")


def rows(xml):
    root = ET.fromstring(xml)
    if root.findtext("{*}author/{*}uri") != "https://www.youtube.com/channel/" + CHANNEL_ID:
        raise ValueError("Unexpected YouTube channel. Archive left intact.")
    result = {}
    for entry in root.findall("{*}entry"):
        vid = entry.findtext("{*}videoId", "")
        name = entry.findtext("{*}title", "").strip()
        url = entry.find("{*}link[@rel='alternate']").attrib["href"]
        if not VIDEO_ID.fullmatch(vid) or vid in result or not name:
            raise ValueError("Invalid or duplicate video in the public feed")
        if entry.findtext("{*}channelId") != CHANNEL_ID or url not in {
            "https://www.youtube.com/watch?v=" + vid,
            "https://www.youtube.com/shorts/" + vid,
        }:
            raise ValueError("Unexpected video source")
        stamp = datetime.fromisoformat(entry.findtext("{*}published").replace("Z", "+00:00"))
        group = entry.find("{*}group/{*}community/{*}statistics")
        result[vid] = dict(title=name, date=stamp.astimezone(LOCAL).date().isoformat(),
                           url=url, thumbnail=f"https://i.ytimg.com/vi/{vid}/mqdefault.jpg",
                           views=int(group.get("views", "0")) if group is not None else 0)
    if not result:
        raise ValueError("No public entries. Archive left intact.")
    return result


def merge(existing, fresh):
    # Retain every older entry verbatim, including any editorial fields.
    old = {}
    for block in re.split(r"(?m)(?=^- id: )", existing):
        if not block.strip():
            continue
        top = re.fullmatch(r'- id: "?([A-Za-z0-9_-]{11})"?', block.splitlines()[0])
        if not top or top[1] in old:
            raise ValueError("Unexpected archive format or duplicate id")
        old[top[1]] = block.rstrip() + "\n"
    merged = []
    for vid, fields in fresh.items():
        extra = []
        if vid in old:
            for line in old.pop(vid).splitlines()[1:]:
                if not any(line.startswith(f"  {key}: ") for key in fields):
                    extra.append(line)
        row = "- id: " + json.dumps(vid) + "\n"
        row += "".join(f"  {key}: {json.dumps(value, ensure_ascii=False)}\n"
                       for key, value in fields.items())
        merged.append(row + "".join(s + "\n" for s in extra))
    return "".join(merged + list(old.values()))


def select_public(fresh, requested):
    if requested is None:
        return fresh
    if not VIDEO_ID.fullmatch(requested) or requested not in fresh:
        raise ValueError("The selected video is not listed in MBBFM's current public feed. No change made.")
    return {requested: fresh[requested]}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--video-id", help="Require this exact public video and update this entry only.")
    options = parser.parse_args()
    request = urllib.request.Request(FEED_URL, headers={"User-Agent": "Mozilla/5.0 MBBFM/1.0"})
    with urllib.request.urlopen(request, timeout=25) as response:
        fresh = rows(response.read())
    selected = select_public(fresh, options.video_id)
    before = OUT.read_text("utf-8")
    after = merge(before, selected)
    if before != after:
        temp = OUT.with_suffix(".yml.tmp")
        temp.write_bytes(after.encode("utf-8"))
        temp.replace(OUT)
    print(f"{len(fresh)} public entries checked, {after.count('- id: ')} videos in archive.")
