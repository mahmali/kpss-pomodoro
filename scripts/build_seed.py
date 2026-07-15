#!/usr/bin/env python3
"""
Build Sources/KPSSPomodoro/Resources/seed.json from a simple playlist manifest.

Usage:
    scripts/build_seed.py scripts/playlists.txt

playlists.txt format (one playlist per line):
    <topic-name> | <series-name> | <playlist-url>

Blank lines and lines starting with # are ignored.

Example:
    Tarih      | Tarih Kampı 2026        | https://youtube.com/playlist?list=PLxxx
    Türkçe     | Türkçe Ana Kamp         | https://youtube.com/playlist?list=PLyyy
    Coğrafya   | Coğrafya Konu Anlatımı  | https://youtube.com/playlist?list=PLzzz

For each playlist the script calls yt-dlp to enumerate videos, then writes:
    Sources/KPSSPomodoro/Resources/seed.json
"""

import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Sources/KPSSPomodoro/Resources/seed.json"

TOPIC_COLORS = {
    "Türkçe":           "#B4453D",
    "Matematik":        "#3B4F94",
    "Geometri":         "#207A6F",
    "Tarih":            "#7B3948",
    "Coğrafya":         "#4E7548",
    "Vatandaşlık":      "#C48A3D",
    "Güncel Bilgiler":  "#C56B4A",
    "Eğitim Bilimleri": "#7A4A78",
}

def fetch_playlist(url: str) -> list[dict]:
    """Return list of {title, url} for videos in playlist."""
    print(f"  fetching: {url}")
    result = subprocess.run(
        ["yt-dlp",
         "--flat-playlist",
         "--dump-json",
         "--no-warnings",
         url],
        capture_output=True, text=True, check=True
    )
    videos = []
    for line in result.stdout.splitlines():
        line = line.strip()
        if not line:
            continue
        entry = json.loads(line)
        vid = entry.get("id")
        title = entry.get("title") or vid or "Untitled"
        video_url = entry.get("url") or (f"https://www.youtube.com/watch?v={vid}" if vid else None)
        if not video_url:
            continue
        # Normalize youtube URLs
        if video_url.startswith("http") is False:
            video_url = f"https://www.youtube.com/watch?v={vid}"
        videos.append({"title": title, "url": video_url})
    return videos

def parse_manifest(path: Path) -> list[dict]:
    entries = []
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        parts = [p.strip() for p in line.split("|")]
        if len(parts) != 3:
            print(f"skipping malformed line: {line}", file=sys.stderr)
            continue
        topic, name, url = parts
        entries.append({"topic": topic, "name": name, "url": url})
    return entries

def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    manifest = Path(sys.argv[1])
    if not manifest.exists():
        print(f"manifest not found: {manifest}", file=sys.stderr)
        return 1

    entries = parse_manifest(manifest)
    print(f"Loaded {len(entries)} playlist(s) from {manifest}")

    seen_topics: set[str] = set()
    topics_out: list[dict] = []
    playlists_out: list[dict] = []

    for e in entries:
        print(f"\n[{e['topic']}] {e['name']}")
        if e["topic"] not in seen_topics:
            seen_topics.add(e["topic"])
            topics_out.append({
                "name": e["topic"],
                "colorHex": TOPIC_COLORS.get(e["topic"], "#3949AB"),
            })
        try:
            videos = fetch_playlist(e["url"])
        except subprocess.CalledProcessError as err:
            print(f"  yt-dlp failed: {err.stderr.strip()[:200]}", file=sys.stderr)
            videos = []
        print(f"  {len(videos)} video")
        playlists_out.append({
            "name": e["name"],
            "url": e["url"],
            "topic": e["topic"],
            "videos": videos,
        })

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(
        json.dumps({"topics": topics_out, "playlists": playlists_out},
                   ensure_ascii=False, indent=2),
        encoding="utf-8"
    )
    print(f"\nWrote {OUT} ({sum(len(p['videos']) for p in playlists_out)} videos total)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
