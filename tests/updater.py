"""The WindwardUI updater, against a pretend game folder and a pretend GitHub: what it tells the addon, what it installs and
when, what it refuses."""
import io, json, os, re, sys, tempfile, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
TMP = tempfile.mkdtemp(prefix="wui-updater-")
os.environ["WINDWARDUI_HOME"] = os.path.join(TMP, "home")
sys.path.insert(0, os.path.join(HERE, "..", "updater"))
import windwardui_updater as U  # noqa: E402

fails = []


def check(ok, what):
    if not ok:
        fails.append(what)
        print("FAIL", what)


def game(version, files=None):
    root = tempfile.mkdtemp(dir=TMP)
    addons = os.path.join(root, "_forever_", "Interface", "AddOns")
    live = os.path.join(addons, "WindwardUI")
    os.makedirs(os.path.join(live, "Media"))
    for name, text in {"WindwardUI.toc": f"## Title: WindwardUI\n## Version: {version}\nCore.lua\n", "Core.lua": "-- old\n",
                       "Gone.lua": "-- only in the old one\n", "Media/leaf.tga": "leaf", **(files or {})}.items():
        with open(os.path.join(live, name), "w", encoding="utf-8") as f:
            f.write(text)
    sv = os.path.join(root, "_forever_", "WTF", "Account", "1", "SavedVariables")
    os.makedirs(sv)
    return addons, os.path.join(sv, "WindwardUI.lua")


def release_zip(version, extra=None):
    b = io.BytesIO()
    with zipfile.ZipFile(b, "w") as z:
        z.writestr("WindwardUI/WindwardUI.toc", f"## Title: WindwardUI\n## Version: {version}\nCore.lua\n")
        z.writestr("WindwardUI/Core.lua", "-- new\n")
        z.writestr("WindwardUI/Media/leaf.tga", "leaf")
        z.writestr("WindwardUI/Companion.lua", "WindwardUI_CompanionData = WindwardUI_CompanionData\n")
        for k, v in (extra or {}).items():
            z.writestr(k, v)
    return b.getvalue()


ZIPS = {}


def fake_fetch(url, accept=None, etag=None):
    if url == U.API:
        v = ZIPS["latest"]
        body = {"tag_name": "v" + v, "body": "- Brighter fires\n- *Faster* maps\nnot a note",
                "assets": [{"name": f"WindwardUI-{v}.zip", "browser_download_url": "zip:" + v, "size": len(ZIPS[v])}]}
        return json.dumps(body).encode(), "etag-" + v
    return ZIPS[url[4:]], None


U.fetch = fake_fetch


def companion(addons):
    with open(os.path.join(addons, "WindwardUI", "Companion.lua"), encoding="utf-8") as f:
        return f.read()


def version(addons):
    return U.toc_version(os.path.join(addons, "WindwardUI"))


# one game reached by two paths (Steam's ~/.steam/steam is a link to ~/.local/share/Steam): watched once
real = tempfile.mkdtemp(dir=TMP)
os.makedirs(os.path.join(real, "WindwardUI"))
open(os.path.join(real, "WindwardUI", "WindwardUI.toc"), "w").close()
try:
    os.symlink(real, os.path.join(TMP, "link"), target_is_directory=True)
    check(len(U.unique([real, os.path.join(TMP, "link")])) == 1, "one game found twice through a link")
except (OSError, NotImplementedError):
    check(callable(getattr(U, "unique", None)), "no unique()")

# versions
check(U.newer("3.10.0", "3.9.9") and not U.newer("3.1.1", "3.1.1") and U.newer("v3.2", "3.1.9"), "versions compared as text")

# a new release, nothing asked: downloaded, said to be ready, nothing installed
ZIPS["latest"], ZIPS["3.2.0"] = "3.2.0", release_zip("3.2.0")
addons, sv = game("3.1.1")
state = {}
U.step([addons], state, check=True)
c = companion(addons)
check(version(addons) == "3.1.1", "installed without being asked")
check('latest = "3.2.0"' in c and "ready = true" in c and 'installed = "3.1.1"' in c, "the addon not told: " + c)
check('"Brighter fires"' in c and '"Faster maps"' in c and "not a note" not in c, "release notes not passed on")

# asked for in the game: installed, the old one kept, the updater's own file left, what is gone removed
with open(sv, "w", encoding="utf-8") as f:
    f.write('WindwardUIDB = {\n["update"] = {\n["want"] = "3.2.0",\n["tries"] = 0,\n},\n["opt"] = {\n["autoupdate"] = false,\n},\n}\n')
check(U.wishes(addons) == ("3.2.0", False), "the wish not read")
U.step([addons], state, check=False)
live = os.path.join(addons, "WindwardUI")
check(version(addons) == "3.2.0", "asked for, not installed")
check(open(os.path.join(live, "Core.lua")).read() == "-- new\n" and not os.path.exists(os.path.join(live, "Gone.lua")), "files not replaced")
check("WindwardUI_CompanionData = {" in companion(addons) and 'installed = "3.2.0"' in companion(addons), "the updater's file lost")
kept = __import__("glob").glob(os.path.join(U.HOME, "backup", "3.1.1-*"))
check(len(kept) == 1 and os.path.isfile(os.path.join(kept[0], "Gone.lua")), "the old version not kept")

# install by itself, when the player said so
addons2, sv2 = game("3.1.1")
with open(sv2, "w", encoding="utf-8") as f:
    f.write('WindwardUIDB = {\n["opt"] = {\n["autoupdate"] = true,\n},\n}\n')
U.step([addons2], state, check=False)
check(version(addons2) == "3.2.0", "autoupdate did not install")

# never over a git checkout
addons3, sv3 = game("3.1.1")
os.makedirs(os.path.join(addons3, "WindwardUI", ".git"))
with open(sv3, "w", encoding="utf-8") as f:
    f.write('WindwardUIDB = {\n["opt"] = {\n["autoupdate"] = true,\n},\n}\n')
U.step([addons3], state, check=False)
check(version(addons3) == "3.1.1", "installed over a git checkout")

# a zip that reaches out of its folder, or says it is something else: refused
for bad in ({"../evil.lua": "x"}, {"Other/x.lua": "x"}):
    v = "3.3.%d" % len(ZIPS)
    ZIPS["latest"], ZIPS[v] = v, release_zip(v, bad)
    addons4, _ = game("3.1.1")
    st = {}
    U.step([addons4], st, check=True)
    check("ready = false" in companion(addons4) and version(addons4) == "3.1.1", f"a bad zip accepted: {bad}")

__import__("shutil").rmtree(TMP, ignore_errors=True)
print("ok   updater" if not fails else f"BAD  updater ({len(fails)})")
sys.exit(1 if fails else 0)
