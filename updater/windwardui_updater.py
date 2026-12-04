#!/usr/bin/env python3
"""WindwardUI updater: keeps the WindwardUI addon up to date, from the game.

A World of Warcraft addon cannot reach the internet or change its own files, so this small program does it beside the
game (the way WeakAuras Companion and the CurseForge app do):

  * Every half hour it asks GitHub for the newest WindwardUI release, downloads it and checks it.
  * It tells the addon, through a file the addon reads as the game loads (WindwardUI/Companion.lua). In the game,
    WindwardUI says that an update is ready, with one button.
  * That button saves the request and reloads the interface. This program sees the request in WindwardUI's saved
    settings, puts the new version in place and keeps the old one aside, and the addon reloads once more into it.
  * With "/windward autoupdate on" it installs a new version as soon as it has one; the next reload or login uses it.

Nothing but the Python standard library. Runs on Windows, macOS and Linux (SteamOS too).

    python3 windwardui_updater.py            keep watching (what the autostart runs)
    python3 windwardui_updater.py --once     check, install what was asked for, and stop
    python3 windwardui_updater.py --install  start with the computer (Windows: Startup folder; Linux: systemd user unit)
    python3 windwardui_updater.py --uninstall
    python3 windwardui_updater.py --addons "<path to Interface/AddOns>"   if the game is somewhere else
"""
import argparse, glob, io, json, os, re, shutil, sys, time, urllib.error, urllib.request, zipfile, zlib

REPO = "jordanallenlewis/WindwardUI"
API = f"https://api.github.com/repos/{REPO}/releases/latest"
CHECK_EVERY = 30 * 60
WATCH_EVERY = 0.25
HOME = os.environ.get("WINDWARDUI_HOME") or os.path.join(os.path.expanduser("~"), ".windwardui")
AGENT = "WindwardUI-updater"


def log(msg):
    os.makedirs(HOME, exist_ok=True)
    line = time.strftime("%Y-%m-%d %H:%M:%S ") + msg
    print(line, flush=True)
    try:
        with open(os.path.join(HOME, "updater.log"), "a", encoding="utf-8") as f:
            f.write(line + "\n")
        path = os.path.join(HOME, "updater.log")
        if os.path.getsize(path) > 512 * 1024:
            with open(path, encoding="utf-8") as f:
                tail = f.readlines()[-2000:]
            with open(path, "w", encoding="utf-8") as f:
                f.writelines(tail)
    except OSError:
        pass


# ---------------------------------------------------------------- versions
def parts(v):
    v = (v or "").strip().lstrip("vV")
    return tuple(int(x) for x in re.findall(r"\d+", v)[:4]) or (0,)


def newer(a, b):
    """a is a newer version than b"""
    return parts(a) > parts(b)


# ---------------------------------------------------------------- where the game is
def candidates():
    home = os.path.expanduser("~")
    pats = [
        r"C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns",
        r"C:\Program Files\World of Warcraft\_forever_\Interface\AddOns",
        r"D:\World of Warcraft\_forever_\Interface\AddOns",
        "/Applications/World of Warcraft/_forever_/Interface/AddOns",
        home + "/.local/share/Steam/steamapps/compatdata/*/pfx/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns",
        home + "/.steam/steam/steamapps/compatdata/*/pfx/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns",
        home + "/Games/*/drive_c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns",
    ]
    out = []
    for p in pats:
        for d in glob.glob(p):
            if os.path.isfile(os.path.join(d, "WindwardUI", "WindwardUI.toc")):
                out.append(d)
    return unique(out)


def unique(dirs):
    """each game once, also when it is reached by two paths (a link)"""
    out, seen = [], set()
    for d in dirs:
        k = os.path.normcase(os.path.realpath(d))
        if k not in seen:
            seen.add(k)
            out.append(d)
    return out


def toc_version(folder):
    try:
        with open(os.path.join(folder, "WindwardUI.toc"), encoding="utf-8-sig") as f:
            m = re.search(r"^## Version:\s*(\S+)", f.read(), re.M)
            return m.group(1) if m else None
    except OSError:
        return None


def saved(addons):
    """WindwardUI's saved settings files, newest first"""
    wtf = os.path.normpath(os.path.join(addons, "..", "..", "WTF", "Account"))
    files = glob.glob(os.path.join(wtf, "*", "SavedVariables", "WindwardUI.lua"))
    return sorted(files, key=lambda p: os.path.getmtime(p), reverse=True)


def wishes(addons):
    """what the player asked for in the game: an update to a version, and whether to install without asking"""
    want, auto = None, False
    for path in saved(addons):
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                s = f.read()
        except OSError:
            continue
        m = re.search(r'\["update"\]\s*=\s*\{[^{}]*?\["want"\]\s*=\s*"([^"]+)"', s, re.S)
        if m and (want is None or newer(m.group(1), want)):
            want = m.group(1)
        if re.search(r'\["autoupdate"\]\s*=\s*true', s):
            auto = True
    return want, auto


# ---------------------------------------------------------------- GitHub
def fetch(url, accept="application/vnd.github+json", etag=None):
    req = urllib.request.Request(url, headers={"User-Agent": AGENT, "Accept": accept})
    if etag:
        req.add_header("If-None-Match", etag)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.read(), r.headers.get("ETag")
    except urllib.error.HTTPError as e:
        if e.code == 304:
            return None, etag
        raise


def latest(state):
    body, etag = fetch(API, etag=state.get("etag"))
    if body is None:
        return state.get("release")
    rel = json.loads(body)
    tag = rel.get("tag_name", "")
    asset = next((a for a in rel.get("assets", []) if re.fullmatch(r"WindwardUI-[\w.]+\.zip", a.get("name", ""))), None)
    if not asset:
        return None
    state["etag"] = etag
    state["release"] = {"version": tag.lstrip("vV"), "url": asset["browser_download_url"], "size": asset.get("size"),
                        "notes": notes(rel.get("body") or "")}
    return state["release"]


def notes(body):
    out = []
    for line in body.splitlines():
        line = line.strip()
        if line.startswith(("- ", "* ")):
            out.append(re.sub(r"[*_\x60]", "", line[2:]).strip())
    return out[:6]


def stage(release):
    """the release, downloaded and checked, ready to go in: its WindwardUI folder"""
    v = release["version"]
    dest = os.path.join(HOME, "stage", v)
    folder = os.path.join(dest, "WindwardUI")
    if toc_version(folder) == v:
        return folder
    data, _ = fetch(release["url"], accept="application/octet-stream")
    if release.get("size") and len(data) != release["size"]:
        raise ValueError(f"download of {v} is {len(data)} bytes, expected {release['size']}")
    z = zipfile.ZipFile(io.BytesIO(data))
    names = z.namelist()
    for n in names:
        if n.startswith(("/", "\\")) or ".." in n.replace("\\", "/").split("/") or not n.startswith("WindwardUI/"):
            raise ValueError(f"unexpected path in {v}: {n}")
    shutil.rmtree(dest, ignore_errors=True)
    tmp = dest + ".part"
    shutil.rmtree(tmp, ignore_errors=True)
    z.extractall(tmp)
    if toc_version(os.path.join(tmp, "WindwardUI")) != v:
        shutil.rmtree(tmp, ignore_errors=True)
        raise ValueError(f"the zip of {v} does not say it is {v}")
    os.replace(tmp, dest)
    log(f"ready: WindwardUI {v}")
    return folder


# ---------------------------------------------------------------- the addon's side
def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ").replace("\r", " ") + '"'


def tell(addons, release, ready, auto):
    """the file the addon reads as the game loads"""
    folder = os.path.join(addons, "WindwardUI")
    installed = toc_version(folder)
    rows = [f"v = 1", f"installed = {lua_str(installed or '')}", f"checked = {int(time.time())}", f"auto = {'true' if auto else 'false'}"]
    if release:
        rows.append(f"latest = {lua_str(release['version'])}")
        rows.append(f"ready = {'true' if ready else 'false'}")
        rows.append("notes = { " + ", ".join(lua_str(n) for n in release.get("notes", [])) + " }")
    text = ("-- Written by the WindwardUI updater (windwardui_updater.py) for the addon to read as the game loads. "
            "Rewritten by it; changes here do not last.\nWindwardUI_CompanionData = { " + ", ".join(rows) + " }\n")
    path = os.path.join(folder, "Companion.lua")
    try:
        with open(path, encoding="utf-8") as f:
            if f.read() == text:
                return
    except OSError:
        pass
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.replace(tmp, path)


def same(a, b):
    try:
        if os.path.getsize(a) != os.path.getsize(b):
            return False
        with open(a, "rb") as fa, open(b, "rb") as fb:
            return fa.read() == fb.read()
    except OSError:
        return False


OWN = ("Companion.lua",)  # written here, not part of a release


def install(addons, staged, version):
    """the staged version in, file by file, the old one kept aside (the last three). File by file, because a running game
    can hold a file it has open (a font): one that has not changed is left alone, and one that has and cannot be written
    yet waits for the next try."""
    live = os.path.join(addons, "WindwardUI")
    if os.path.isdir(os.path.join(live, ".git")):
        log(f"not installing {version} over a git checkout at {live}")
        return False
    old = toc_version(live) or "unknown"
    # one copy of each game's old version, also when it takes more than one try
    where = "%08x" % zlib.crc32(os.path.abspath(addons).encode("utf-8"))
    kept = glob.glob(os.path.join(HOME, "backup", f"{old}-{where}-*"))
    keep = kept[0] if kept else os.path.join(HOME, "backup", f"{old}-{where}-{time.strftime('%Y%m%d-%H%M%S')}")
    if not kept:
        os.makedirs(os.path.dirname(keep), exist_ok=True)
        shutil.copytree(live, keep)
    new = set()
    stuck = []
    # the table of contents last: until it is in, the game still loads the old version as a whole
    files = []
    for root, _, names in os.walk(staged):
        for n in names:
            files.append(os.path.relpath(os.path.join(root, n), staged))
    files.sort(key=lambda r: r == "WindwardUI.toc")
    for rel in files:
        new.add(os.path.normcase(rel))
        if rel in OWN:
            continue
        src, dst = os.path.join(staged, rel), os.path.join(live, rel)
        if same(src, dst):
            continue
        if rel == "WindwardUI.toc" and stuck:
            break
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        tmp = dst + ".windwardui-new"
        try:
            shutil.copyfile(src, tmp)
            os.replace(tmp, dst)
        except OSError as e:
            stuck.append(f"{rel} ({e.strerror or e})")
            try:
                os.remove(tmp)
            except OSError:
                pass
    if stuck:
        log(f"WindwardUI {version} half in: in use, tried again soon: " + ", ".join(stuck))
        return False
    for root, _, names in os.walk(live):
        for n in names:
            rel = os.path.relpath(os.path.join(root, n), live)
            if os.path.normcase(rel) not in new and rel not in OWN:
                try:
                    os.remove(os.path.join(root, n))
                except OSError:
                    pass
    backups = sorted(glob.glob(os.path.join(HOME, "backup", "*")), key=os.path.getmtime)
    for b in backups[:-3]:
        shutil.rmtree(b, ignore_errors=True)
    log(f"installed WindwardUI {version} in {addons} (was {old}; kept in {keep})")
    return True


# ---------------------------------------------------------------- the loop
def load_state():
    try:
        with open(os.path.join(HOME, "state.json"), encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def save_state(state):
    os.makedirs(HOME, exist_ok=True)
    with open(os.path.join(HOME, "state.json"), "w", encoding="utf-8") as f:
        json.dump(state, f)


def step(addons_list, state, check):
    release = state.get("release")
    if check:
        try:
            release = latest(state)
            state["checkedAt"] = time.time()
        except Exception as e:  # offline, rate-limited: try again later
            log(f"could not ask GitHub: {e}")
    staged = None
    for addons in addons_list:
        installed = toc_version(os.path.join(addons, "WindwardUI"))
        want, auto = wishes(addons)
        ready = False
        if release and newer(release["version"], installed or "0"):
            try:
                staged = staged or stage(release)
                ready = True
            except Exception as e:
                log(f"could not get {release['version']}: {e}")
            go = ready and (auto or (want and not newer(release["version"], want) and newer(want, installed or "0")))
            if go and install(addons, staged, release["version"]):
                ready = False
        tell(addons, release, ready, auto)
    save_state(state)


def stamp(addons_list):
    out = []
    for a in addons_list:
        for p in saved(a):
            try:
                out.append((p, os.path.getmtime(p)))
            except OSError:
                pass
    return out


def run(addons_list, once):
    state = load_state()
    log("watching " + "; ".join(addons_list))
    step(addons_list, state, check=True)
    if once:
        return
    last_check, seen, told = time.time(), stamp(addons_list), time.time()
    while True:
        time.sleep(WATCH_EVERY)
        now = stamp(addons_list)
        due = time.time() - last_check > CHECK_EVERY
        # a request in the saved settings, a check that is due, or now and then the file the addon reads (a copy of the
        # addon put in by hand has none)
        if now != seen or due or time.time() - told > 10:
            seen, told = now, time.time()
            if due:
                last_check = time.time()
            try:
                step(addons_list, state, check=due)
            except Exception as e:
                log(f"error: {e}")


# ---------------------------------------------------------------- starting with the computer
def autostart(on):
    me = os.path.abspath(__file__)
    if os.name == "nt":
        startup = os.path.join(os.environ.get("APPDATA", ""), r"Microsoft\Windows\Start Menu\Programs\Startup")
        path = os.path.join(startup, "WindwardUI updater.cmd")
        if on:
            exe = shutil.which("pythonw") or sys.executable.replace("python.exe", "pythonw.exe")
            with open(path, "w", encoding="utf-8") as f:
                f.write(f'@echo off\r\nstart "" "{exe}" "{me}"\r\n')
            log(f"starts with Windows: {path}")
            os.startfile(path)
        elif os.path.exists(path):
            os.remove(path)
            log("no longer starts with Windows")
        return
    if sys.platform.startswith("linux"):
        unit_dir = os.path.expanduser("~/.config/systemd/user")
        unit = os.path.join(unit_dir, "windwardui-updater.service")
        if on:
            os.makedirs(unit_dir, exist_ok=True)
            with open(unit, "w", encoding="utf-8") as f:
                f.write("[Unit]\nDescription=WindwardUI updater\nAfter=network-online.target\n\n[Service]\n"
                        f"ExecStart={sys.executable} {me}\nRestart=on-failure\nRestartSec=60\n\n[Install]\nWantedBy=default.target\n")
            os.system("systemctl --user daemon-reload && systemctl --user enable --now windwardui-updater.service")
            log(f"starts with the computer: {unit}")
        else:
            os.system("systemctl --user disable --now windwardui-updater.service")
            if os.path.exists(unit):
                os.remove(unit)
            log("no longer starts with the computer")
        return
    log("start it with the computer yourself: run this file at login")


def main():
    ap = argparse.ArgumentParser(description="Keeps the WindwardUI addon up to date.")
    ap.add_argument("--addons", action="append", help="Interface/AddOns folder of the game (found by itself when left out)")
    ap.add_argument("--once", action="store_true")
    ap.add_argument("--install", action="store_true")
    ap.add_argument("--uninstall", action="store_true")
    a = ap.parse_args()
    if a.install or a.uninstall:
        autostart(a.install)
        return
    addons = a.addons or candidates()
    if not addons:
        log("WindwardUI not found; tell me where with --addons")
        sys.exit(1)
    run(addons, a.once)


if __name__ == "__main__":
    main()
