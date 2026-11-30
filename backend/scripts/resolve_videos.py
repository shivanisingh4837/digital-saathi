"""Find each lesson's video on the app's OFFICIAL YouTube channel, ahead of time.

    YOUTUBE_API_KEY=$(cat ../.secrets/youtube_api_key) python3 scripts/resolve_videos.py
    ... --write      save the found video ids into app/data/lessons.yaml

Prints, for every lesson with a video: the channel's real name (check it is the official one!)
and the video found. Uses ~1 search per lesson (default quota ~100 searches a day). With
--write, `video_id` and `title` are added, so /api/ask needs no search at request time.
Check the printed videos before using --write."""
from __future__ import annotations

import os
import sys

import yaml

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
from app.utils.youtube_client import YouTubeClient  # noqa: E402

LESSONS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "app", "data", "lessons.yaml")


def main() -> int:
    key = os.getenv("YOUTUBE_API_KEY", "").strip()
    if not key:
        print("YOUTUBE_API_KEY is not set.")
        return 1
    yt = YouTubeClient(key, timeout_s=10)
    with open(LESSONS, encoding="utf-8") as fh:
        text = fh.read()
    data = yaml.safe_load(text)
    found: dict[tuple[str, str], tuple[str, str]] = {}
    checked: set[str] = set()
    for item in data["saathi"] + data["app_howtos"]:
        video = item.get("video")
        if not video:
            continue
        channel = video["channel"]
        if channel not in checked:
            info = yt.channel(channel)
            print(f"\nchannel {channel}: {info['title'] if info else 'NOT FOUND'}"
                  f"{'  <- check this is the official channel' if info else ''}")
            checked.add(channel)
        results = yt.search_channel(channel, video["query"])
        if results:
            vid, title = results[0]["video_id"], results[0]["title"]
            found[(item["id"], video["query"])] = (vid, title)
            print(f"  {item['id']:<20} https://www.youtube.com/watch?v={vid}   {title}")
        else:
            print(f"  {item['id']:<20} no video found (app will show a channel search link)")

    if "--write" in sys.argv and found:
        out = []
        current = None
        for line in text.splitlines():
            stripped = line.strip()
            if stripped.startswith("- id: "):
                current = stripped.removeprefix("- id: ").strip()
            if stripped.startswith("video: {channel:") and current:
                for (task_id, query), (vid, title) in found.items():
                    if task_id == current and f'query: "{query}"' in stripped and "video_id" not in stripped:
                        safe_title = title.replace('"', "'")
                        line = line.rstrip()[:-1] + f', video_id: "{vid}", title: "{safe_title}"}}'
            out.append(line)
        with open(LESSONS, "w", encoding="utf-8") as fh:
            fh.write("\n".join(out) + "\n")
        print(f"\nSaved {len(found)} video ids into app/data/lessons.yaml")
    elif found:
        print("\nRun again with --write to save these ids.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
