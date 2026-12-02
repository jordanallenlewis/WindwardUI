"""Release and game-update helpers. Standard library only; run by the workflows, or by hand.

  release.py notes              what this version brings, as Markdown
  release.py zip OUT            the zip players install
  release.py curseforge ZIP     upload it (CF_API_KEY in the environment; nothing is done without it)
  release.py game               mark the addon for a new game version, if there is one
"""
import datetime, json, os, re, sys, urllib.request, uuid, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "WindwardUI")
TOC = os.path.join(ADDON, "WindwardUI.toc")
CHANGES = os.path.join(ADDON, "Changes.lua")
PROJECT = 1845112
OPTIONAL = ["ellesmereui", "openmap", "openmap-minimap", "shortest-path-forever", "spoken", "questie", "dialogueui", "leatrix-plus", "baganator", "better-forever-xp", "lucid", "emberscampfire", "forever-interact"]


def read(p):
    return open(p, encoding="utf-8", newline="").read()


def field(name):
    return re.search(rf"^## {name}: (\S+)", read(TOC), re.M).group(1)


VERSION = field("Version")


def notes():
    body = re.search(r'\{ "' + re.escape(VERSION) + r'", "[^"]*", \{(.*?)\n  \} \}', read(CHANGES), re.S).group(1)
    return "\n".join("- " + s for s in re.findall(r'^\s+"(.*)",\s*$', body, re.M))


def make_zip(out):
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for d, _, files in os.walk(ADDON):
            for f in sorted(files):
                p = os.path.join(d, f)
                z.write(p, os.path.relpath(p, ROOT).replace(os.sep, "/"))
        if "WindwardUI/LICENSE" not in z.namelist():
            z.write(os.path.join(ROOT, "LICENSE"), "WindwardUI/LICENSE")


def get(url, **headers):
    req = urllib.request.Request(url, headers={"User-Agent": "addon-release", **headers})
    return json.load(urllib.request.urlopen(req, timeout=60))


def curseforge(path):
    key = os.environ.get("CF_API_KEY", "").strip("﻿ \r\n")
    if not key:
        print("no CF_API_KEY: not uploaded to CurseForge")
        return
    n = int(field("Interface"))
    name = f"{n // 10000}.{n // 100 % 100}.{n % 100}"
    ids = [v["id"] for v in get("https://wow.curseforge.com/api/game/versions", **{"X-Api-Token": key}) if v["name"] == name]
    if not ids:
        sys.exit(f"CurseForge does not know game version {name} yet")
    meta = {"changelog": notes(), "changelogType": "markdown", "displayName": f"WindwardUI {VERSION}", "gameVersions": ids, "releaseType": "release",
            "relations": {"projects": [{"slug": s, "type": "optionalDependency"} for s in OPTIONAL]}}
    rel = meta["relations"]["projects"]
    while True:
        edge = uuid.uuid4().hex
        body = (f'--{edge}\r\nContent-Disposition: form-data; name="metadata"\r\n\r\n{json.dumps(meta)}\r\n'
                f'--{edge}\r\nContent-Disposition: form-data; name="file"; filename="{os.path.basename(path)}"\r\n'
                "Content-Type: application/zip\r\n\r\n").encode() + open(path, "rb").read() + f"\r\n--{edge}--\r\n".encode()
        req = urllib.request.Request(f"https://wow.curseforge.com/api/projects/{PROJECT}/upload-file", body, {
            "X-Api-Token": key, "User-Agent": "addon-release", "Content-Type": f"multipart/form-data; boundary={edge}"})
        try:
            print("CurseForge file", json.load(urllib.request.urlopen(req, timeout=120)))
            return
        except urllib.error.HTTPError as e:
            why = e.read().decode("utf-8", "replace")[:400]
            print("CurseForge:", e.code, why)
            left = [r for r in rel if r["slug"] + "\u0027" not in why and "'" + r["slug"] + "'" not in why]
            if not rel:
                break
            rel[:] = left if len(left) < len(rel) else []  # leave out the one it does not know, else all of them
            if not rel:
                meta.pop("relations", None)
    sys.exit("the upload to CurseForge failed")


def game():
    live = get("https://wago.tools/api/builds/wowf/latest")["version"].split(".")
    new = int(live[0]) * 10000 + int(live[1]) * 100 + int(live[2])
    old = int(field("Interface"))
    print(f"addon {old}, game {new}")
    if new <= old or new > old + 20000:
        return
    a, b, c = VERSION.split(".")
    version = f"{a}.{b}.{int(c) + 1}"
    name = ".".join(live[:3])
    toc = re.sub(r"^## Interface: \d+", f"## Interface: {new}", read(TOC), flags=re.M)
    toc = re.sub(r"^## Version: \S+", f"## Version: {version}", toc, flags=re.M)
    today = datetime.date.today()
    entry = f'  {{ "{version}", "{today:%B} {today.day}, {today.year}", {{\n    "Ready for game version {name}.",\n  }} }},\n'
    changes = read(CHANGES).replace("ns.CHANGES = {\n", "ns.CHANGES = {\n" + entry, 1)
    open(TOC, "w", encoding="utf-8", newline="").write(toc)
    open(CHANGES, "w", encoding="utf-8", newline="").write(changes)
    print("marked as", version)
    if os.environ.get("GITHUB_OUTPUT"):
        open(os.environ["GITHUB_OUTPUT"], "a").write(f"changed=true\nversion={version}\ngame={name}\n")


if __name__ == "__main__":
    what = sys.argv[1]
    if what == "notes":
        print(notes())
    elif what == "zip":
        make_zip(sys.argv[2])
    elif what == "curseforge":
        curseforge(sys.argv[2])
    elif what == "game":
        game()
