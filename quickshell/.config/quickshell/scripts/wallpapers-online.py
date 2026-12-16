#!/usr/bin/env python3
"""Backend of the wallpaper browser (modules/wallbrowser). Prints JSON.

  wallpapers-online.py wallhaven <query> <sorting> <page> [<hex color>]
      sorting: toplist | date_added | random. SFW only, at least 1920x1080.
      -> {"items": [...], "page": n, "lastPage": n}
  wallpapers-online.py github <owner/repo>
      every image in the repo (cached a day: GitHub allows 60 anonymous
      requests an hour) -> {"items": [...], "folders": [...]}
  wallpapers-online.py download <url> <file name>
      saves to ~/Pictures/Wallpapers/ (kept if already there), where the
      pill's Wallpapers panel and the random picker find it
      -> {"path": "..."}

Errors -> {"error": "..."}. Only wallhaven.cc, GitHub and their image hosts
are contacted, with a generic User-Agent and no API key.
"""
import json
import os
import sys
import time
import urllib.parse
import urllib.request

UA = "dotfiles-wallpaper-browser"
CACHE = os.path.expanduser("~/.cache/quickshell/wallpapers")
SAVE_DIR = os.path.expanduser("~/Pictures/Wallpapers")
IMAGE_EXT = (".png", ".jpg", ".jpeg", ".webp")

# Wallhaven only filters by these colors: pick the nearest
WALLHAVEN_COLORS = """660000 990000 cc0000 cc3333 ea4c88 993399 663399 333399 0066cc 0099cc
66cccc 77cc33 669900 336600 666600 999900 cccc33 ffff00 ffcc33 ff9900 ff6600 cc6633 996633
663300 000000 999999 cccccc ffffff 424153""".split()


def get(url, timeout=20):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def nearest_color(hexcolor):
    h = hexcolor.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))

    def dist(c):
        return (int(c[0:2], 16) - r) ** 2 + (int(c[2:4], 16) - g) ** 2 + (int(c[4:6], 16) - b) ** 2
    return min(WALLHAVEN_COLORS, key=dist)


def human(size):
    for unit in ("B", "KB", "MB"):
        if size < 1024:
            return f"{size:.0f} {unit}"
        size /= 1024
    return f"{size:.1f} GB"


def wallhaven(query, sorting, page, color=""):
    params = {
        "q": query, "categories": "110", "purity": "100", "sorting": sorting,
        "atleast": "1920x1080", "page": page,
    }
    if sorting == "toplist":
        params["topRange"] = "1M"
    if color:
        params["colors"] = nearest_color(color)
    data = json.loads(get("https://wallhaven.cc/api/v1/search?" + urllib.parse.urlencode(params)))
    items = [{
        "id": "wallhaven-" + w["id"],
        "thumb": w["thumbs"]["large"],
        "url": w["path"],
        "name": os.path.basename(w["path"]),
        "file": os.path.basename(w["path"]),
        "resolution": w["resolution"],
        "size": human(w["file_size"]),
        "page": w["url"],
        "colors": w.get("colors", []),
    } for w in data.get("data", [])]
    meta = data.get("meta", {})
    return {"items": items, "page": meta.get("current_page", 1), "lastPage": meta.get("last_page", 1)}


def github(repo):
    os.makedirs(CACHE, exist_ok=True)
    cache = os.path.join(CACHE, "github-" + repo.replace("/", "_") + ".json")
    if os.path.exists(cache) and time.time() - os.path.getmtime(cache) < 86400:
        with open(cache) as f:
            return json.load(f)
    info = json.loads(get(f"https://api.github.com/repos/{repo}"))
    branch = info["default_branch"]
    tree = json.loads(get(f"https://api.github.com/repos/{repo}/git/trees/{branch}?recursive=1"))
    items = []
    for t in tree.get("tree", []):
        path = t["path"]
        if t["type"] != "blob" or not path.lower().endswith(IMAGE_EXT):
            continue
        url = f"https://raw.githubusercontent.com/{repo}/{branch}/" + urllib.parse.quote(path)
        folder = path.rsplit("/", 1)[0] if "/" in path else ""
        items.append({
            "id": f"github-{repo}-{path}",
            "thumb": url,              # GitHub has no thumbnails: the window scales it down
            "url": url,
            "name": os.path.basename(path),
            # file name when saved: GitHub names clash ("1.png"), so prefixed
            "file": repo.split("/")[1] + "-" + os.path.basename(path),
            "folder": folder,
            "resolution": "",
            "size": human(t.get("size", 0)),
            "page": f"https://github.com/{repo}/blob/{branch}/" + urllib.parse.quote(path),
            "colors": [],
        })
    folders = sorted({i["folder"] for i in items if i["folder"]})
    result = {"items": items, "folders": folders, "truncated": bool(tree.get("truncated"))}
    with open(cache, "w") as f:
        json.dump(result, f)
    return result


def download(url, name):
    os.makedirs(SAVE_DIR, exist_ok=True)
    name = os.path.basename(name) or "wallpaper"
    path = os.path.join(SAVE_DIR, name)
    if not os.path.exists(path):
        data = get(url, timeout=120)
        tmp = path + ".part"
        with open(tmp, "wb") as f:
            f.write(data)
        os.replace(tmp, path)
    return {"path": path}


def main(argv):
    try:
        cmd = argv[1]
        if cmd == "wallhaven":
            out = wallhaven(argv[2], argv[3], int(argv[4]), argv[5] if len(argv) > 5 else "")
        elif cmd == "github":
            out = github(argv[2])
        elif cmd == "download":
            out = download(argv[2], argv[3])
        else:
            out = {"error": "unknown command " + cmd}
    except Exception as e:  # network errors, rate limits, bad JSON
        msg = str(e)
        if "403" in msg and len(argv) > 1 and argv[1] == "github":
            msg = "GitHub's hourly limit for anonymous requests is used up, try again later"
        out = {"error": msg}
    print(json.dumps(out))


if __name__ == "__main__":
    main(sys.argv)
