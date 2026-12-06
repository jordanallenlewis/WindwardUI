"""Everything that can be checked without the game. python tests/run.py  (pip install lupa)

  --accept   write tests/layouts.json anew, after a change to the solver that is meant (raise ENGINE in Solve.lua first)
"""
import json, os, random, re, sys
from lupa import lua51 as lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "WindwardUI")
GOLD = os.path.join(ROOT, "tests", "layouts.json")
fails = []


def check(ok, what):
    if not ok:
        fails.append(what)
        if len(fails) < 40:
            print("FAIL", what)


def read(*p):
    return open(os.path.join(*p), encoding="utf-8").read()


TOC = read(ADDON, "WindwardUI.toc")
LUA = [l.strip() for l in TOC.splitlines() if l.strip().endswith(".lua")]
VERSION = re.search(r"^## Version: (\S+)", TOC, re.M).group(1)


# ---- the package
def package():
    for f in LUA:
        check(os.path.exists(os.path.join(ADDON, f)), f"{f} is in the toc but not in the folder")
    for f in os.listdir(ADDON):
        check(not f.endswith(".lua") or f in LUA, f"{f} is in the folder but not in the toc")
    check(re.fullmatch(r"\d+\.\d+\.\d+", VERSION), "version is not x.y.z")
    newest = re.search(r'\{ "(\d+\.\d+\.\d+)"', read(ADDON, "Changes.lua")).group(1)
    check(newest == VERSION, f"Changes.lua starts with {newest}, the toc says {VERSION}")
    media = set(os.listdir(os.path.join(ADDON, "Media")))
    menu = read(ADDON, "Menu.lua")
    for name in re.findall(r'MEDIA \.\. "([\w\-.]+)"', menu) + [n + ".tga" for n in re.findall(r'newPage\("[^"]+", "(\w+)"', menu)]:
        check(name in media, f"Media/{name} is missing")
    for name in re.findall(r'art\(\w+, "(\w+)"', menu):
        check(name + ".tga" in media, f"Media/{name}.tga is missing")
    for f in LUA:
        src = read(ADDON, f)
        check("loadstring" not in src and "RunScript" not in src, f"{f} runs text as code")


def runtime():
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    L.globals().VERSION = VERSION
    L.execute(read(ROOT, "tests", "wow.lua"))
    return L


def load(L, only=None):
    ns = L.table()
    loader = L.eval("function(s, n, ns) return assert(loadstring(s, n))('WindwardUI', ns) end")
    for f in LUA:
        if only is None or f in only:
            loader(read(ADDON, f), f, ns)
    return ns


# ---- the whole addon, started and walked through
def start(name, db=None, pad=False):
    L = runtime()
    g = L.globals()
    g.PAD = pad
    if db is not None:
        g.WindwardUIDB = L.eval(db)
    ns = load(L)
    for e in (("ADDON_LOADED", "WindwardUI"), ("PLAYER_LOGIN",), ("PLAYER_ENTERING_WORLD",)):
        g.fire(*e)
    g.tick()
    for page in ("home", "autopilot", "layout", "screens", "elements", "controller", "fonts", "share", "what's new", "about"):
        ns.ToggleMenu(page)
        g.tick()
    for e in ("DISPLAY_SIZE_CHANGED", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED"):
        g.fire(e)
        g.tick()
    log = list((g.WindwardUIDB.padLog or L.table()).values())
    check(not any("ERR" in x for x in log), f"{name}: " + "; ".join(x for x in log if "ERR" in x))
    check((g.WindwardUIDB.schema or 0) >= ns.SCHEMA, f"{name}: schema {g.WindwardUIDB.schema}")
    check(len(list(g.UISpecialFrames.values())) == 1, f"{name}: the window was not built")
    return L, g, ns


def whole():
    for pad in (False, True):
        L, g, ns = start(f"new install, pad {pad}", pad=pad)
        for k in ("xptop", "focus", "map", "autopad", "fonts", "windows", "padbags", "sheathe", "chatkey", "route", "prompt", "rest", "rested", "camp", "bezel"):
            check(ns.on(k) is False, f"{k} is on in a new install")
        check(ns.on("layout") is True, "arranging is off in a new install")
    L, g, ns = start("commands")
    for c in ("", "help", "layout", "layout on", "fonts on", "fonts off", "rest", "comfort off", "comfort on", "fire", "welcome", "margin 40", "margin x", "restore", "use", "use WUI1-x",
              "undo", "hide", "hide", "weapon", "refresh", "nonsense", "  ", "news", "screens", "rested on", "camp on"):
        g.SlashCmdList.WINDWARDUI(c)
        g.tick()
    check(ns.on("layout") is True, "/windward layout turned arranging off")
    log = list(g.WindwardUIDB.padLog.values())
    check(not any("ERR" in x for x in log), "commands: " + "; ".join(x for x in log if "ERR" in x))
    L, g, ns = start("thin", pad=True)
    for n in (1, 2, 3):
        ns.thin = L.eval("function() return %d end" % n)
        g.tick()
    log = list(g.WindwardUIDB.padLog.values())
    check(not any("ERR" in x for x in log), "thin: " + "; ".join(x for x in log if "ERR" in x))
    L, g, ns = start("guard")
    boom = ns.guard("test part", L.eval("function() error('x') end"))
    for _ in range(40):
        boom()
    check(ns.stopped("test part") and not ns.stopped("arranging"), "guard does not stop a failing part, or stops others")


# ---- settings of every version that was ever released, and damaged ones. Add a line with each release; never change one.
OLD = {
    "1.0.0": '{ margin = 40, last = { pad = { W = 1600 } }, opt = { focus = false }, padLog = { "x" } }',
    "1.1.0": '{ schema = 2, opt = { xptop = true, el_buffs = false }, screens = { ["3840x2160"] = { margin = 30, scale = 0.64 } } }',
    "1.2.0": '{ schema = 2, opt = { windows = true, padbags = true, route = true }, starter = { state = "on", left = { Questie = true }, done = {}, was = {}, opt = {}, addons = {}, cvars = {} } }',
    "1.3.0": '{ schema = 2, opt = { prompt = true, room = false }, starter = { state = "on", left = {}, done = { EllesmereUI = 2 }, was = {}, opt = {}, addons = {}, cvars = {}, cvarRev = 2 } }',
    "1.3.1": '{ schema = 2, opt = { el_arrow = false }, want = { arrow = { 1, 2, 0, 90 } } }',
    "2.0.0": '{ schema = 2, opt = { rest = true, wide = false }, screens = { ["1280x800"] = { auto = 0.7 } }, sized = "1280x800", sizeWas = 1, welcome = "done", starter = { state = "on", who = "Player-91-1", chat = true, left = {}, done = { EllesmereUI = 2 }, was = {}, opt = {}, addons = {}, cvars = {}, cvarRev = 3 } }',
    "3.1.8": '{ schema = 2, lootFeed = true, recorder = { on = true, snaps = {}, fights = {} } }',
    "3.1.9": '{ schema = 2, lootFeed = true, recorder = { on = true, snaps = {}, fights = {} } }',
}
ODD = {
    "from the future": "{ schema = 99, opt = { layout = true }, something = { 1 }, screens = {} }",
    "wrong types": '{ opt = 5, screens = { ["3840x2160"] = 7, [4] = {}, ["x"] = {} }, margin = "a", padLog = true, want = 3, trips = 1, undo = 2 }',
    "wrong values": '{ schema = 2, screens = { ["3840x2160"] = { margin = -9e9, scale = 1e9, layouts = { kbm = { W = "a" }, pad = 5 } } },'
                    " want = { buffs = { 9, 1, 0 / 0, 2 }, tip = 4 } }",
    "not a table": "7",
}


def fonts():
    L, g, ns = start("fonts", "{ schema = 2, opt = { fonts = true }, fonts = { chat = { file = 'x', size = 1e9, color = { 'a', 2 }, flags = 'EVIL' }, quest = 5 } }")
    f = ns.fontSet("chat")
    check(f.size == 180 and f.flags is None and f.color[2] == 1, "damaged font settings are used")
    for name, group in {"ChatFontNormal": "chat", "GameTooltipText": "tooltip", "QuestFont": "quest", "SystemFont_Huge1": "titles", "ZoneTextFont": "zone",
                        "NumberFontNormal": "numbers", "SomethingNew": "interface", "SystemFont_NamePlate": "plates"}.items():
        check(ns.fontGroup(name) == group, f"{name} is in {ns.fontGroup(name)}")


def settings():
    for name, db in {**OLD, **ODD}.items():
        for pad in (False, True):
            start("settings " + name, db, pad)
    L, g, ns = start("1.0.0", OLD["1.0.0"])
    check(ns.margin() == 40, "1.0.0: margin lost")
    check(ns.on("focus") is False and ns.on("map") is True and ns.on("xptop") is True, "1.0.0: options changed")
    check(g.WindwardUIDB.backup is not None, "1.0.0: no copy before the migration")
    check(ns.restoreBackup() is True and g.WindwardUIDB.margin == 40, "the copy cannot be restored")
    L, g, ns = start("1.1.0", OLD["1.1.0"])
    check(ns.margin() == 30 and ns.on("xptop") is True and ns.on("el_buffs") is False, "1.1.0: settings changed")
    L, g, ns = start("future", ODD["from the future"])
    check(g.WindwardUIDB.schema == 99 and g.WindwardUIDB.something is not None, "newer settings were touched")


# ---- Autopilot: on, written, taken back
def autopilot():
    L, g, ns = start("autopilot", pad=True)
    L.execute("""
      HAVE = { Questie = false, Leatrix_Plus = true, EllesmereUI = true, EllesmereUIMinimap = true, EllesmereUIBags = true, OpenMapMinimap = true, Baganator = false, Syndicator = false }
      C_AddOns.DoesAddOnExist = function(i) return HAVE[i] ~= nil end
      C_AddOns.GetAddOnEnableState = function(i) return HAVE[i] and 2 or 0 end
      C_AddOns.EnableAddOn = function(i) HAVE[i] = true end
      C_AddOns.DisableAddOn = function(i) HAVE[i] = false end
      C_AddOns.IsAddOnLoaded = function(i) return i == "Leatrix_Plus" or i == "EllesmereUI" end
      LeaPlusDB = { AutoSellJunk = "Off", Mine = 1 }
      EllesmereUIDB = { activeProfile = "A", ppUIScale = 1, profiles = { A = { addons = { EllesmereUIChat = { chat = { bgAlpha = 1 } } } }, B = {} } }
      function GetCVar() return "1" end
    """)
    check(ns.starterApply() is True, "autopilot does not start")
    check(all(ns.on(k) for k in ("xptop", "focus", "map", "windows", "sheathe", "chatkey", "route", "prompt", "room", "rest", "padbags")), "autopilot: an extra is off")
    check(g.HAVE["Questie"] and not g.HAVE["EllesmereUIMinimap"], "autopilot: addons")
    check(g.HAVE["Baganator"] and not g.HAVE["EllesmereUIBags"], "autopilot: controller bags")
    g.fire("PLAYER_LOGOUT")
    chat = g.EllesmereUIDB.profiles.A.addons.EllesmereUIChat.chat
    check(g.LeaPlusDB.AutoSellJunk == "On" and g.LeaPlusDB.Mine == 1 and chat.bgAlpha == 0.15, "autopilot: values not written")
    check(g.EllesmereUIDB.profiles.A.addons.EllesmereUIUnitFrames is None, "autopilot made a module's settings")
    left = dict(g.WindwardUIDB.starter.left.items())
    check("Leatrix_Plus" not in left and "Questie" in left, f"autopilot: left {left}")
    chat.bgAlpha = 0.5  # changed by the player since
    check(ns.starterUndo() is True, "autopilot cannot be taken back")
    g.fire("PLAYER_LOGOUT")
    check(g.LeaPlusDB.AutoSellJunk == "Off" and g.LeaPlusDB.FasterLooting is None and g.EllesmereUIDB.ppUIScale == 1, "autopilot: values not put back")
    check(chat.bgAlpha == 0.5, "autopilot: undo overwrote the player's own change")
    check(not g.HAVE["Questie"] and g.HAVE["EllesmereUIMinimap"] and g.HAVE["EllesmereUIBags"] and not g.HAVE["Baganator"], "autopilot: addons not put back")
    check(not ns.on("xptop") and g.WindwardUIDB.starter.state == "off", "autopilot: extras not put back")
    for db in ("5", "{ state = 'on' }", "{ state = 'on', left = 3, was = 4, opt = 'x', done = 7 }", "{ state = 'undo', was = { a = 5, b = { var = 'nope', way = { 1 } } } }"):
        L, g, ns = start("autopilot " + db, "{ schema = 2, starter = " + db + " }")
        g.fire("PLAYER_LOGOUT")
        log = list(g.WindwardUIDB.padLog.values()) if g.WindwardUIDB.padLog else []
        check(not any("ERR" in x for x in log), "autopilot " + db + ": " + "; ".join(x for x in log if "ERR" in x))
    check(abs(ns.windowScale(340, 444, 1600, 1200) - 1.5) < 1e-6 and ns.windowScale(1500, 1100, 1600, 1200) == 1, "window scale")
    pieces, last = ns.routePieces(L.eval("{ { walk = true, way = { { 0, 0 }, { 1, 0 }, { 1, 1 } } }, { from = { 1, 1 }, to = { 2, 2 } } }"), L.eval("function(p) return p[1], p[2] end"))
    check(len(list(pieces.values())) == 3 and last[1] == 2, "route pieces")
    T = L.table_from
    R = lambda *a: T(list(a))
    check(ns.overlap(R(0, 0, 10, 10), R(5, 5, 20, 20)) and not ns.overlap(R(0, 0, 10, 10), R(10, 0, 20, 10)), "overlap")
    win = R(100, 100, 900, 900)
    x, y = ns.beside(R(200, 200, 500, 400), T([win]), 2133, 1200)
    check(not ns.overlap(R(x, y, x + 300, y + 200), win) and x >= 4 and y >= 4 and x + 300 <= 2129 and y + 200 <= 1196, f"beside: {x} {y}")
    check(ns.beside(R(0, 0, 300, 200), T([R(0, 0, 2133, 1200)]), 2133, 1200) in (None, (None, None)), "beside: no room")
    for u, want in (({}, None), ({"busy": True, "soft": True, "softNear": True}, None), ({"soft": True, "softNear": True}, "Talk"),
                    ({"soft": True, "softNear": True, "softObject": True}, "Use"), ({"soft": True, "softNear": True, "softLoot": True}, "Loot"),
                    ({"soft": True, "target": True, "targetTalk": True}, "Talk"), ({"target": True, "targetEnemy": True}, "Attack"),
                    ({"target": True}, None), ({"near": True}, "Attack")):
        got = ns.promptFor(T(u))
        check((got[0] if isinstance(got, tuple) else got) == want, f"prompt {u}: {got}")
    # nameplates came with 1.3.0: written for someone who had Autopilot on before, and nothing else again
    L, g, ns = start("autopilot later", "{ schema = 2, starter = { state = 'on', left = {}, done = { EllesmereUI = true }, was = {}, opt = {}, addons = {}, cvars = {} } }")
    L.execute("""
      C_AddOns.DoesAddOnExist = function(i) return i == "EllesmereUI" end
      C_AddOns.IsAddOnLoaded = function(i) return i == "EllesmereUI" end
      EllesmereUIDB = { activeProfile = "A", ppUIScale = 1, profiles = { A = { addons = { EllesmereUIChat = { chat = { bgAlpha = 1 } }, EllesmereUINameplates = {} } } } }
    """)
    ns.starterKeep()
    g.fire("PLAYER_LOGOUT")
    addons = g.EllesmereUIDB.profiles.A.addons
    check(addons.EllesmereUINameplates.friendlyNPCNameSize == 17 and addons.EllesmereUIChat.chat.bgAlpha == 1, "autopilot: later settings")
    check(g.WindwardUIDB.starter.done.EllesmereUI == 3 and g.WindwardUIDB.starter.cvarRev == 3, "autopilot: not noted as done")
    # 3.2: one look on every computer, whatever profile it came with
    prof = g.EllesmereUIDB.profiles.A
    check(prof.fonts and prof.fonts["global"] == "__blizzard" and addons.EllesmereUIChat.chat.useForeverStyle == True, "autopilot: the look")
    check(g.EllesmereUIDB.ppUIScale == 1, "autopilot: wrote a size of the interface (the size is per screen)")
    # 3.1.7: Shortest Path leads on the map and minimap, with no arrow floating over the world; also for who had it before
    L, g, ns = start("autopilot route", "{ schema = 2, starter = { state = 'on', left = {}, done = { ShortestPathForever = true }, was = {}, opt = {}, addons = {}, cvars = {} } }")
    L.execute("""
      C_AddOns.DoesAddOnExist = function(i) return i == "ShortestPathForever" end
      C_AddOns.IsAddOnLoaded = function(i) return i == "ShortestPathForever" end
      ShortestPathForeverDB = { arrow = true, minimapLine = false }
    """)
    ns.starterKeep()
    g.fire("PLAYER_LOGOUT")
    spf = g.ShortestPathForeverDB
    check(spf.arrow is False and spf.minimapLine is True and spf.mapLine is True, f"autopilot: Shortest Path's arrow on, or its route off the maps {dict(spf.items())}")
    L, g, ns = start("chat")
    ns.toggleChat(); g.tick()
    check(ns.chatHidden() is True, "chat not hidden")
    ns.toggleChat()
    check(ns.chatHidden() is False, "chat not back")


# ---- codes. These may be posted anywhere, so they work for ever; never change one.
CODES = {
    "WUI1-bTIwO3M2NDA7b0xY-ab7d": (20, 0.64, {"layout": True, "xptop": True}),
}


def codes():
    L = runtime()
    g = L.globals()
    g.WindwardUIDB = L.table()
    ns = load(L, ("Core.lua", "Bus.lua", "Store.lua", "Share.lua"))
    T = L.table_from
    for c, (margin, size, opt) in CODES.items():
        d = ns.decode(c)
        check(not isinstance(d, tuple) and d.margin == margin and abs(d.size - size) < 1e-6 and dict(d.opt.items()) == opt, "old code: " + c)
    rnd = random.Random(1)
    keys = sorted(ns.PLACEABLE.keys())
    for _ in range(400):
        want = {k: [rnd.randint(0, 2), rnd.randint(0, 2), rnd.randint(-900, 900), rnd.randint(-900, 900)] for k in rnd.sample(keys, rnd.randint(0, len(keys)))}
        t = T({"margin": rnd.randint(0, 120), "size": rnd.randint(400, 1150) / 1000,
               "opt": T({"layout": rnd.random() < .5, "xptop": rnd.random() < .5}), "want": T({k: T(v) for k, v in want.items()})})
        code = ns.encode(t)
        check(re.fullmatch(r"WUI1-[\w+]*-[0-9a-f]{4}", code), "code has odd characters: " + code)
        d = ns.decode("hey, try this: " + code + " :)")
        if isinstance(d, tuple):
            check(False, "code does not come back: " + code)
            continue
        check(d.margin == t.margin and abs(d.size - t.size) < 1e-6, "margin or size does not come back: " + code)
        check({k: list(v.values()) for k, v in d.want.items()} == want, "places do not come back: " + code)
        check(d.opt.layout == t.opt.layout and d.opt.xptop == t.opt.xptop, "options do not come back: " + code)
        i = rnd.randrange(5, len(code) - 6)
        bad = code[:i] + ("A" if code[i] != "A" else "B") + code[i + 1:]
        # the last letter of the body carries spare bits, so compare what it says
        e = ns.decode(bad)
        check(isinstance(e, tuple) or ns.encode(e) == code, "a damaged code is accepted: " + bad)
    for s in ("", "x", "WUI1-", "WUI1--0000", "WUI9-abcd-1234", "WUI1-" + "A" * 3900 + "-0000", 7, None):
        check(isinstance(ns.decode(s), tuple), f"accepted {s!r}")
    for _ in range(2000):
        ns.decode("WUI1-" + "".join(chr(rnd.randint(33, 126)) for _ in range(rnd.randint(0, 80))) + "-%04x" % rnd.randrange(65536))


# ---- the solver
L0 = lupa.LuaRuntime(unpack_returned_tuples=True)
NS0 = L0.table()
L0.eval("function(s, ns) assert(loadstring(s))('x', ns) end")(read(ADDON, "Catalog.lua"), NS0)
L0.eval("function(s, ns) assert(loadstring(s))('x', ns) end")(read(ADDON, "Solve.lua"), NS0)
for _f in ("Theme.lua", "Devices.lua", "Comfort.lua"):
    L0.eval("function(s, ns) assert(loadstring(s))('x', ns) end")(read(ADDON, _f), NS0)
T = L0.table_from
SIZE = dict(xp=[851, 15], rep=[851, 15], chat=[495, 217], dm1=[300, 200], dm2=[300, 200], tip=[280, 165], buffs=[439, 129], debuffs=[295, 76],
            queue=[45, 45], durability=[58, 75], boss=[232, 420], tot=[120, 49], focus=[232, 100], speech=[570, 155], group=[321, 299],
            rolls=[300, 345], errors=[512, 60], arrow=[120, 110])
PLACED = ["dm1", "dm2", "tip", "buffs", "debuffs", "queue", "durability", "boss", "tot", "focus", "speech", "group", "rolls", "errors", "arrow"]
COMES_AND_GOES = {"party", "alerts", "speech", "tip"}  # may cover what is under them when there is no room


def solved(W, H, M, pad, middle, obs=(), keep=None, want=None, have=None, shown=None, k=1, wide=False, raw=False, side=0):
    C = W / 2
    s = {n: T(v) for n, v in SIZE.items() if have is None or n in have}
    s["mm"], s["mmMove"], s["mmInset"] = T([W - 270 * k, H - 330 * k, 250 * k, 310 * k]), True, 27 * k
    s["auraMiddle"] = middle or None
    Y = H / 2 - 600 * k  # these hang from the middle of the screen
    s["cluster"] = T([C - 113 * k, 266 * k + Y, 226 * k, 225 * k])
    s["units"] = T({"target": T([C + 139 * k, 350 * k + Y, 278 * k, 120 * k]), "player": T([C - 417 * k, 350 * k + Y, 278 * k, 120 * k])})
    s["dmShown"] = s["groupShown"] = True
    s["wide"] = wide or None
    s["side"] = side or None
    s["obs"] = T([T(list(o)) for o in obs])
    if pad:
        s["ring"] = T(dict(w=656 * k, h=202 * k, low=-47 * k, high=123 * k, half=174 * k))
        s["quest"], s["questUnder"] = T([270 * k, 170 * k]), True
    else:
        s.pop("rolls", None)
        s["quest"] = T([W - 316, H - 775, 260, 400])
    if shown:
        s["shown"] = T(shown)
    s = T(s)
    o = NS0.solve(W, H, M, s, keep, want)
    if raw:
        return s, o
    return {k: [v[i] for i in (1, 2, 3, 4)] for k, v in o.items() if not isinstance(v, (int, float)) and k != "bars"}


def sound(name, W, H, M, r, strict):
    for k, (x, y, w, h) in r.items():
        if k in ("alerts", "party", "ring"):
            continue
        if k == "mm":  # its header may be above the screen
            h -= 27
        check(x >= -1 and y >= -1 and x + w <= W + 1 and y + h <= H + 1, f"{name}: {k} off screen {[round(v) for v in (x, y, w, h)]}")
        if k not in ("xp", "rep", "chat", "buffs"):
            check(x >= M - 1 and y >= M - 1 and x + w <= W - M + 1 and y + h <= H - M + 1, f"{name}: {k} in the margin {[round(v) for v in (x, y, w, h)]}")
    if not strict:
        return
    ks = sorted(k for k in r if k not in COMES_AND_GOES and k != "ring")
    for i, a in enumerate(ks):
        for b in ks[i + 1:]:
            A, B = r[a], r[b]
            ox = min(A[0] + A[2], B[0] + B[2]) - max(A[0], B[0])
            oy = min(A[1] + A[3], B[1] + B[3]) - max(A[1], B[1])
            if {a, b} <= {"arrow", "buffs", "debuffs"}:  # it hangs under the icons there are, over room that is not in use
                continue
            spare = A[3] / 3 + 1 if a == "buffs" else 1  # the last third of the buff bar does not count
            check(ox <= 1 or oy <= spare, f"{name}: {a} on {b}")


# ---- who decides what is visible
def visible():
    L = runtime()
    ns = load(L, ("Core.lua", "Catalog.lua", "Stage.lua", "Rules.lua"))
    f = L.execute("""
      local f = { a = 0.8 }
      function f:GetAlpha() return self.a end
      function f:SetAlpha(v) self.a = v end
      function f:GetName() return "X" end
      return f
    """)
    st = ns.stage
    st.vote(f, "window", 0)
    check(f.a == 0, "stage: not out of sight")
    f.SetAlpha(f, 0.5)  # its addon wants something else meanwhile
    check(f.a == 0 and st.own(f) == 0.5, "stage: its addon got through, or was not heard")
    st.vote(f, "rest", 0)
    st.vote(f, "window", None)
    check(f.a == 0 and st.any("rest") and not st.any("window"), "stage: one reason gone, another still there")
    st.vote(f, "rest", None, 0.2)
    for _ in range(3):
        st.turn(0.05)
        check(0 < f.a < 0.5, f"stage: no fade back, {f.a}")
    st.turn(0.05); st.turn(0.05)
    check(abs(f.a - 0.5) < 1e-6 and not st.has(f, "rest"), f"stage: not given back, {f.a}")
    st.vote(f, "rest", 0, 1.0)
    st.turn(0.5)
    check(abs(f.a - 0.25) < 1e-6, f"stage: half way is {f.a}")
    st.clear("rest")
    check(abs(f.a - 0.5) < 1e-6, "stage: not back at once")
    # a secret can only be kept and given back
    L.execute("SECRET = setmetatable({}, { __index = function() error('compared') end }); function issecretvalue(v) return v == SECRET end")
    ns = load(L, ("Core.lua", "Catalog.lua", "Stage.lua", "Rules.lua"))
    g = L.execute("local f = { a = SECRET } function f:GetAlpha() return self.a end function f:SetAlpha(v) self.a = v end function f:GetName() return 'Y' end return f")
    ns.stage.vote(g, "rest", 0, 1.2)
    check(g.a == 0, "stage: a secret is not out of sight at once")
    ns.stage.vote(g, "rest", None, 0.2)
    check(L.eval("function(v) return v == SECRET end")(g.a), "stage: a secret is not given back")
    # an EllesmereUI bar is never in between
    e = L.execute("local f = { a = 1 } function f:GetAlpha() return self.a end function f:SetAlpha(v) self.a = v end function f:GetName() return 'ERB_Health' end return f")
    ns.stage.vote(e, "rest", 0, 1.2)
    check(e.a == 0, "stage: a bar whose addon reads it back is in between")

    # calm or not
    T = L.table_from
    calm = lambda seq: [bool(ns.calm(T(f), mem, t)) for mem in [L.table()] for t, f in seq]
    R = {"resting": True}
    check(calm([(0, R)]) == [True], "calm: not from the start in an inn")
    check(calm([(0, {}), (10, R), (13, R), (14.5, R)]) == [False, False, False, True], "calm: too soon on entering")
    check(calm([(0, R), (1, {**R, "combat": True}), (4, R), (5.5, R)]) == [True, False, False, True], "calm: combat")
    check(calm([(0, R), (1, {})]) == [True, False], "calm: outside")
    for k in ("hostile", "busy", "held"):
        check(calm([(0, R), (1, {**R, k: True}), (3, R), (6, R)]) == [True, False, False, True], "calm: " + k)
    def gone(**f):
        t = ns.resting(T({"resting": True, "level": 20, **f}), L.table(), 100)
        return {k for k, v in t.items() if v}
    ALL = {"buffs", "debuffs", "bars", "meters", "units", "target", "buttons"}
    check(gone() == ALL, f"rest: {gone()}")
    check(gone(debuff=True) == ALL - {"debuffs"} and gone(expiring=True) == ALL - {"buffs"}, "rest: effects")
    check(gone(healthAt=97) == ALL - {"units"} and gone(healthAt=50) == ALL, "rest: health")
    check(gone(target=True) == ALL - {"target"} and gone(level=3) == ALL - {"buttons"}, "rest: target, level")
    check(gone(soft=True) == ALL - {"buttons"} and gone(soft=True, prompt=True) == ALL, "rest: someone to talk to")
    check(gone(combat=True) == set(), "rest: combat")
    for k in ALL:
        check(ns.catalog.REST[k] is not None, "rest: no group " + k)
    for n in ("MicroMenuContainer", "BagsBar", "Minimap", "MinimapCluster", "ObjectiveTrackerFrame"):
        for k, grp in ns.catalog.REST.items():
            names = list((grp.names or L.table()).values())
            check(n not in names and not ns.catalog.like(n, grp.like), f"rest: {n} is in {k}")


def clashes(W, H, M, pad, thin=1, dev=None):
    """what is on something else, with what a player on their own has"""
    gone = {k for k, at in NS0.catalog.THIN.items() if thin >= at}
    obs, side = [], 0
    if dev is not None:
        side = dev.corner * H
        if dev.island:
            iw, ih = dev.island[1] * W, dev.island[2] * H
            obs = [(0, H / 2 - ih / 2, iw, ih), (W - iw, H / 2 - ih / 2, iw, ih)]
    s, o = solved(W, H, M, pad, True, obs, have=set(SIZE) - {"boss", "group", "rolls", "speech", "tip", "focus", "dm2"} - gone, raw=True, side=side)
    return list(NS0.clashes(W, H, M, s, o).values()) + [k + " astray" for k in NS0.astray(W, H, M, s, o).values()]


def layers():
    """no file uses what a higher layer defines: upwards only by the bus"""
    layer, n = {}, -1
    for l in TOC.splitlines():
        if re.match(r"# (\w+)$", l):
            n += 1
        elif l.strip().endswith(".lua"):
            layer[l.strip()] = n
    check(n == 5, f"{n + 1} layers")
    src = {f: re.sub(r"--[^\n]*", "", read(ADDON, f)) for f in LUA}
    where = {}
    for f in LUA:
        for m in re.finditer(r"function ns\.(\w+)|^\s*(ns\.\w+(?:, ns\.\w+)*) = ", src[f], re.M):
            for k in [m.group(1)] if m.group(1) else re.findall(r"ns\.(\w+)", m.group(2)):
                if k not in where or layer[f] < layer[where[k]]:
                    where[k] = f
    for f in LUA:
        for k in set(re.findall(r"\bns\.(\w+)", src[f])):
            check(k not in where or layer[where[k]] <= layer[f], f"{f} uses ns.{k} of {where.get(k)}, a layer above")
    every = "".join(src.values())
    heard, told = set(re.findall(r'ns\.hear\("(\w+)"', every)), set(re.findall(r'ns\.emit\("(\w+)"', every))
    check(heard == told, f"told and not heard, or the other way: {heard ^ told}")
    asked, known = set(re.findall(r'ns\.ask\("(\w+)"', every)), set(re.findall(r'ns\.answer\("(\w+)"', every))
    check(asked == known, f"asked and not answered, or the other way: {asked ^ known}")
    for f in LUA:
        if layer[f] == 2 or f == "Devices.lua":
            check(not re.search(r"\b(CreateFrame|C_Timer|GetTime)\b", src[f]), f"{f} asks the game")


def bus():
    L = runtime()
    ns = load(L, ("Core.lua", "Bus.lua"))
    L.execute("N = 0 LOG = {}")
    ns.plog = L.eval("function(s) LOG[#LOG + 1] = s end")
    ns.emit("x")
    ns.hear("x", L.eval("function() error('boom') end"))
    ns.hear("x", L.eval("function(v) N = N + v end"))
    ns.emit("x", 2)
    check(L.globals().N == 2 and "ERR" in L.globals().LOG[1], "bus: an error of one listener reached another")
    check(ns.ask("nobody") is None, "bus: nobody answers")
    ns.answer("y", L.eval("function(a) return a + 1 end"))
    check(ns.ask("y", 2) == 3, "bus: no answer")


# ---- whatever is behind the glass
def legible():
    C = NS0.theme.C
    rgb = lambda k: [C[k][i] for i in (1, 2, 3, 4)]
    over = lambda top, under: [top[i] * top[3] + under[i] * (1 - top[3]) for i in range(3)]
    def lum(c):
        r, g, b = (v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c[:3])
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    for name, world in {"snow": (0.86, 0.89, 0.94), "sand": (0.85, 0.72, 0.5), "fire": (1, 0.6, 0.2), "grass": (0.35, 0.5, 0.2), "cave": (0, 0, 0)}.items():
        pane = over(rgb("bg"), world)
        on = {"pane": pane, "card": over(rgb("card"), pane), "side": over(rgb("side"), pane)}
        on["hover"] = over(rgb("hover"), on["card"])
        on["list"] = over(rgb("solid"), world)
        for key in ("text", "dim", "leaf", "gold"):
            for k, c in on.items():
                a, b = lum(rgb(key)), lum(c)
                r = (max(a, b) + 0.05) / (min(a, b) + 0.05)
                check(r >= (4.5 if key in ("text", "dim") and k != "hover" else 3.5), f"{key} on {k} over {name}: {r:.1f} to 1")
        for key in ("title", "plain", "quiet", "bronze"):
            a, b = lum(rgb(key)), lum(over(rgb("ground"), world))
            r = (max(a, b) + 0.05) / (min(a, b) + 0.05)
            check(r >= (4.5 if key != "bronze" else 3), f"{key} in the world over {name}: {r:.1f} to 1")
        for k in ("deep", "lift"):
            r = 1.05 / (lum(over(rgb(k), on["pane"])) + 0.05)
            check(r >= 4.5, f"ink on {k} over {name}: {r:.1f} to 1")


# ---- how large, on what
def comfort():
    dev = lambda w, h, pad=True, kind=None: NS0.device(w, h, pad, kind)
    for (w, h, pad), kind in {(2622, 1206, True): "phone", (1206, 2622, True): "phone", (2034, 1398, True): "phone", (2670, 1878, True): "duo", (2853, 2007, False): "duo",
                              (1335, 939, True): "duo", (2732, 2048, True): "tablet", (1280, 800, True): "handheld", (1280, 800, False): "laptop",
                              (3840, 2160, True): "monitor", (1920, 1080, False): "monitor", (1600, 739, True): "phone", (5120, 1440, False): "monitor"}.items():
        check(dev(w, h, pad).kind == kind, f"{w}x{h} is taken for a {dev(w, h, pad).kind}")
    check(dev(3840, 2160, True, "tv").kind == "tv" and dev(3840, 2160, True, "tv").guess is False, "the player's word does not count")
    check(dev(3840, 2160, True, "nonsense").kind == "monitor" and dev(0, 0).kind is not None and dev(None, None).kind is not None, "odd screens")
    check(abs(NS0.arc(12, 768 / NS0.sizeFor(12.5, 300, 60), 300, 60) - 12.5) < 0.01, "arc and size do not agree")
    check(abs(NS0.arc(NS0.readable(0.9, 300, 60), 768 / 0.9, 300, 60) - 16) < 0.05, "readable text is not")
    check(NS0.grown(12, 40) == 12 * NS0.UPTO and NS0.grown(12, 10) == 12 and NS0.grown(12, None) == 12, "grown")
    for (w, h) in ((1920, 1080), (2560, 1440), (2560, 1600), (3840, 2160), (3440, 1440), (1920, 1200), (1366, 768), (1280, 800), (1280, 720), (5120, 1440),
                   (2622, 1206), (2868, 1320), (2736, 1260), (2556, 1179), (2034, 1398), (2670, 1878), (2853, 2007), (2732, 2048), (2360, 1640), (2266, 1488), (1334, 750)):
        for pad in (True, False):
            for kind in (None, "tv", "phone", "tablet"):
                d = dev(w, h, pad, kind)
                clean = lambda v, thin: not clashes(768 / v * w / h, 768 / v, 20, pad, thin, d)
                v, thin, text = NS0.comfort(d, clean)
                name = f"{w}x{h} {d.kind} {'pad' if pad else 'kbm'}"
                a = NS0.arc(12, 768 / v, d.mm, d.cm)
                if "-v" in sys.argv and kind is None:
                    print(f"{name}: {d.diag} in at {d.cm} cm: size {v:.2f} thin {thin}, 12 units {a:.1f}', least text {text:.1f}, has {NS0.arc(NS0.grown(13, text), 768 / v, d.mm, d.cm):.1f}'")
                check(0.64 <= v <= 1.2 and 1 <= thin <= d.dense, f"{name}: size {v} thin {thin}")
                check(a >= 12.3 or v >= 1.19 or not clean(v + 0.05, thin), f"{name}: {a:.1f} minutes of arc at {v}, and there is room")
                c = clashes(768 / v * w / h, 768 / v, 20, pad, thin, d)
                check(not c, f"{name} at {v:.2f}: {c}")


# ---- rested, and by the fire
def camp():
    L = runtime()
    ns = load(L, ("Core.lua", "Bus.lua", "Rules.lua"))
    T = L.table_from
    g = lupa.LuaRuntime(unpack_returned_tuples=True)
    r = g.table()
    g.eval("function(s, ns) assert(loadstring(s))('x', ns) end")(read(ADDON, "Rested.lua"), r)
    for a, w in {(430, 1000, False, 10, 60): ("Rested 43%", 43), (430, 1000, True, 10, 60): ("Resting 43%", 43), (1500, 1000, True, 10, 60): ("Fully rested 150%", 150),
                 (None, 1000, True, 10, 60): ("Resting 0%", 0), (1, 1000, False, 10, 60): ("Rested 1%", 1)}.items():
        check(r.restedText(*a) == w, f"rested {a}: {r.restedText(*a)}")
    check(r.restedText(5, 10, True, 60, 60) is None and r.restedText(5, 0, True, 1, 60) is None and r.restedText(None, None, True, None, None) is None, "rested: at the cap")
    mem = [L.table()]
    for x in (19, 40, 300):
        for w, h in ((495, 217), (430, 120), (200, 400), (0, 0)):
            for right, top in ((980, 670), (500, 260), (100, 50)):
                kw, kh, kt = ns.chatGrown(x, 60, w, h, right, top)
                check(1 <= kw <= 1.6 and 1 <= kh <= 1.75 and 1 <= kt <= 1.4, f"chat grown {kw} {kh} {kt}")
                check(kw == 1 or x + w * kw <= right + 0.01, "chat grown past where it may")
                check(kh == 1 or 60 + h * kh <= top + 0.01, "chat grown past the top")
    at = lambda now, **f: ns.campState(T(f), mem[0], now)
    check(at(0) is None and at(1, near=True) == "near" and at(2, warm=60, near=True) == "warming", "camp: coming to a fire")
    check(at(60, warm=60, benefit=3660) == "blessed" and at(64, benefit=3660) == "blessed" and at(68, warm=90, benefit=3660) == "fireside", "camp: benefits")
    check(at(69, benefit=3660) == "fireside" and at(75, benefit=3660, moving=True) is None and at(76, near=True, benefit=3660) is None, "camp: away, and gone for a moment")
    check(at(200, warm=True, benefit=7000) == "blessed" and at(201, combat=True, benefit=7000) is None and at(202, warm=True, benefit=7000) == "fireside", "camp: again, and combat")
    for i in range(10):
        check(all(at(203 + i * 60 + k, warm=True, benefit=7060 + i * 60) == "fireside" for k in range(0, 60, 5)), "camp: received again every minute is no news")
    check(mem[0].renewed, "camp: renewed")
    # the chat by the fire: a share of any screen, lines that stay readable on very wide ones, never smaller than it was
    for W, H in ((1600, 1200), (2133, 1200), (2800, 1200), (4267, 1200), (900, 1200), (1200, 1200)):
        room = H - 60
        kw, kh, kt = ns.chatCentred(500, 250, W, room)
        cw = 500 * kw
        check(cw <= W * 0.56 + 1 and cw <= room * 1.25 + 1 and kw >= 1 and kh >= 1 and 1 <= kt <= 1.45, f"camp: chat at {W}x{H}")
        check(250 * kh <= room * 0.45 + 1 or kh == 1, f"camp: chat height at {W}x{H}")
    check(at(1000, dead=True, warm=True) is None, "camp: dead")
    mem[0] = L.table() # a fire without a camp: the minute ends with nothing
    check(at(0, near=True) == "near" and at(1, warm=61, near=True) == "warming" and at(60, warm=61, near=True) == "warming", "camp: bare fire")
    check(at(61, near=True) == "warming" and all(at(k, near=True) == "fireside" for k in range(65, 201, 5)), "camp: bare fire, the minute over")
    check(at(201, near=True, moving=True) is None and at(206, near=True) is None and at(207, near=True, warm=267) == "warming", "camp: bare fire, up and down again")
    mem[0] = L.table()
    check(at(1, warm=61, near=True) == "warming" and at(20, near=True, moving=True) == "near", "camp: got up early")
    mem[0] = L.table()
    check(at(5, benefit=999) is None, "camp: benefits that were there at the start")
    for s, w in {-5: "0 s", 0.2: "1 s", 60: "60 s", 120: "2 min", 3599: "1 h", 3600: "1 h", 2700: "45 min"}.items():
        check(ns.span(s) == w, f"span {s}: {ns.span(s)}")


SCREENS = {"4:3": 1600, "3:2": 1800, "16:10": 1920, "16:9": 2133, "18:9": 2400, "19.5:9": 2600, "21:9": 2800, "32:9": 4267}


def solver():
    now = {}
    for shape, W in SCREENS.items():
        for pad in (True, False):
            for middle in (True, False):
                name = f"{shape} {'pad' if pad else 'kbm'}{' middle' if middle else ''}"
                r = solved(W, 1200, 20, pad, middle)
                sound(name, W, 1200, 20, r, True)
                now[name] = {k: [round(v) for v in x] for k, x in sorted(r.items())}
                check(solved(W, 1200, 20, pad, middle) == r, name + ": not the same twice")
                kept = solved(W, 1200, 20, pad, middle, keep=T({k: T(v) for k, v in r.items()}))
                check(kept == r, name + ": a kept layout moved")
    # the screens people have (Steam, October 2026), and small ones: at the size that can be read there
    for (pw, ph) in ((1920, 1080), (2560, 1440), (2560, 1600), (3840, 2160), (3440, 1440), (1920, 1200), (1366, 768), (1280, 800), (1280, 720), (5120, 1440)):
        for pad in (True, False):
            def at(v):
                H = 768 / v
                return H * pw / ph, H
            for M in (0, 20, 60):
                W, H = at(0.64)
                c = clashes(W, H, M, pad)
                check(not c, f"{pw}x{ph} {'pad' if pad else 'kbm'} margin {M}: {c}")
    # what stands on the edge stays within the margin, however far out another screen left it
    for W, H in ((2133, 1200), (1600, 1200), (2867, 1200), (4267, 1200)):
        for x, y in ((2608, 502), (-900, -50), (W - 260, 2), (500, 5000)):
            nx, ny = NS0.inside(x, y, 260, 400, W, H, 20, 20)
            check(20 <= nx <= W - 280 and 20 <= ny <= H - 420, f"edge: {x},{y} on {W}: {nx},{ny}")
    check(NS0.inside(300, 300, 260, 400, 2133, 1200, 20, 20) == (300, 300), "edge: moved without need")
    check(NS0.along("TOPLEFT") == (0, 1) and NS0.along("BOTTOM") == (0.5, 0) and NS0.along("CENTER") == (0.5, 0.5), "edge: anchors")
    # 32:9: within view
    r = solved(4267, 1200, 20, True, True, wide=True)
    for k, (x, y, w, h) in r.items():
        check(x >= 4267 / 2 - 1441 and x + w <= 4267 / 2 + 1441, f"32:9: {k} out of view")
    # action bars on the edge: chat and minimap make way
    for obs in ([(0, 0, 900, 90)], [(0, 0, 400, 300)], [(2133 - 300, 1200 - 300, 300, 300)]):
        r = solved(2133, 1200, 20, False, True, obs=obs)
        for k in ("chat", "mm"):
            x, y, w, h = r[k]
            for o in obs:
                check(min(x + w, o[0] + o[2]) <= max(x, o[0]) + 1 or min(y + h, o[1] + o[3]) <= max(y, o[1]) + 28, f"{k} on an action bar")
    # what was placed by hand is where it was put
    r = solved(2133, 1200, 20, True, True, want=T({"speech": T([0, 1, 40, 100]), "rolls": T([2, 1, 60, -80])}))
    check(abs(r["speech"][0] - 40) < 1 and abs(r["speech"][1] - (600 - 155 / 2 + 100)) < 1, f"speech by hand: {r['speech']}")
    # the arrow hangs right under the icons there are; the buffs are where they are without it
    for shape, W in SCREENS.items():
        base = solved(W, 1200, 20, True, True, have=set(SIZE) - {"arrow"})
        for buffs, debuffs, top in ((0, 0, 0), (35, 0, 41), (86, 0, 92), (35, 32, None), (86, 76, None)):
            r = solved(W, 1200, 20, True, True, shown={"buffs": buffs, "debuffs": debuffs})
            check(r["buffs"] == base["buffs"], f"{shape}: the arrow moves the buffs")
            x, y, w, h = r["arrow"]
            edge = r["buffs"][1] + r["buffs"][3]
            top = None if top is None else edge - top
            check(abs(x + w / 2 - W / 2) < 1, f"{shape}: arrow not in the middle")
            if top is None:
                top = r["debuffs"][1] + r["debuffs"][3] - debuffs - 6
            check(abs(y + h - top) < 1, f"{shape}: arrow at {y + h}, not {top}, with {buffs} and {debuffs}")
    check(abs(NS0.rowsHeight(129, 3, 11, 12, 4) - 35) < 1e-6 and abs(NS0.rowsHeight(129, 3, 11, 12, 12) - 82) < 1e-6
          and abs(NS0.rowsHeight(129, 3, 11, 12, 90) - 129) < 1e-6 and NS0.rowsHeight(129, 3, 11, 12, 0) == 0, "rows of icons")
    # the same screen with another interface size is the same picture
    for k in (0.5, 0.64, 1.3):
        big = {n: [v * k for v in z] for n, z in SIZE.items()}
        a = solved(2133, 1200, 20, True, True, shown={"buffs": 35, "debuffs": 0})
        held = dict(SIZE)
        SIZE.update(big)
        b = solved(2133 * k, 1200 * k, 20 * k, True, True, shown={"buffs": 35 * k, "debuffs": 0}, k=k)
        SIZE.update(held)
        for n in a:
            if n != "alerts":
                check(all(abs(p * k - q) < 1.5 for p, q in zip(a[n], b[n])), f"interface size {k}: {n} {a[n]} {[round(v / k) for v in b[n]]}")
    # whatever is on the screen, every element ends up on it
    rnd = random.Random(2)
    for n in range(1500):
        W, M = rnd.randint(1300, 5200), rnd.choice([0, 20, 60, 120])
        obs = [(rnd.randint(0, W - 40), rnd.randint(0, 1100), rnd.randint(16, 500), rnd.randint(12, 500)) for _ in range(rnd.randint(0, 12))]
        want = T({k: T([rnd.randint(0, 2), rnd.randint(0, 2), rnd.randint(-3000, 3000), rnd.randint(-3000, 3000)]) for k in rnd.sample(PLACED, rnd.randint(0, 4))})
        have = set(rnd.sample(list(SIZE), rnd.randint(0, len(SIZE))))
        r = solved(W, 1200, M, rnd.random() < .5, rnd.random() < .5, obs, None, want, have)
        sound(f"random {n}", W, 1200, 0, r, False)
    # the layouts of this version, in the open: a change to them must come with a higher ENGINE
    engine = int(NS0.ENGINE)
    if "--accept" in sys.argv or not os.path.exists(GOLD):
        with open(GOLD, "w", newline="\n") as f:
            f.write("{\n \"engine\": %d,\n \"layouts\": {\n" % engine)
            f.write(",\n".join(f"  {json.dumps(n)}: {json.dumps(now[n])}" for n in now) + "\n }\n}\n")
        print("wrote", GOLD)
        return
    gold = json.load(open(GOLD))
    changed = [n for n in now if gold["layouts"].get(n) != now[n]]
    check(not changed, f"{len(changed)} layouts changed ({', '.join(changed[:4])}). Meant? Raise ENGINE in Solve.lua, then run with --accept.")
    check(gold["engine"] == engine, f"ENGINE is {engine}, tests/layouts.json was made with {gold['engine']}: run with --accept")


def camera():
    """with a controller, the camera over the shoulder: one DynamicCam situation of WindwardUI's own, and gone when turned off"""
    L = runtime()
    g = L.globals()
    L.execute("""
      DynamicCam = { db = { profile = { situations = { ["300"] = { name = "NPC Interaction", enabled = false } } } }, made = 0, deleted = 0 }
      function DynamicCam:CreateCustomSituation(name)
        self.made = self.made + 1
        local s = { name = name, enabled = false, situationSettings = { cvars = {} } }
        self.db.profile.situations["custom" .. self.made] = s
        return s, "custom" .. self.made
      end
      function DynamicCam:DeleteCustomSituation(id) self.db.profile.situations[id] = nil; self.deleted = self.deleted + 1 end
      function DynamicCam:UpdateSituation() end
      function DynamicCam:EvaluateSituations() end
      ZOOM_NOW = 6
      function GetCameraZoom() return ZOOM_NOW end
      function CameraZoomIn(d) ZOOM_NOW = ZOOM_NOW - d end
      InputUtil = InputUtil or {}
      InputUtil.IsGamepadUIEnabled = function() return true end
    """)
    g.WindwardUIDB = L.eval("{ schema = 2, opt = { camera = true } }")
    ns = load(L)
    for e in (("ADDON_LOADED", "WindwardUI"), ("PLAYER_LOGIN",), ("PLAYER_ENTERING_WORLD", True, False)):
        g.fire(*e)
    for _ in range(8):
        g.tick()
    # the Gamepad UI puts the camera back where it last was as it loads: after that, it comes in over the shoulder
    check(abs(g.ZOOM_NOW - 3) < 0.3, f"camera: not brought in after login, at {g.ZOOM_NOW}")
    def mine():
        return [s for s in g.DynamicCam.db.profile.situations.values() if s.name == "WindwardUI: controller"]
    m = mine()
    check(len(m) == 1 and m[0].enabled and m[0].priority < 110 and "IsGamepadUI" in m[0].condition, "camera: no controller situation")
    if m:
        z = m[0].situationSettings.cvarsZoomBased.test_cameraOverShoulder
        pts = list(z.points.values())
        check(z.enabled and pts[0].value > 0 and pts[-1].value == 0, "camera: not over the shoulder up close and centred far out")
        # half the Gamepad UI's usual distance (about 6), close over the shoulder, in the shoulder part of the curve
        v = m[0].viewZoom
        check(v and v.enabled and v.viewZoomType == "zoom" and v.zoomType == "set" and 2.5 <= v.zoomValue <= 3.5
              and v.zoomValue <= pts[1].zoom, "camera: not close over the shoulder")
    g.ZOOM_NOW = 8
    g.fire("PLAYER_ENTERING_WORLD", False, False)
    for _ in range(4):
        g.tick()
    check(len(mine()) == 1, "camera: made twice")
    check(g.ZOOM_NOW == 8, "camera: pulled in again on a loading screen")
    ns.set("camera", False)
    check(len(mine()) == 0 and g.DynamicCam.db.profile.situations["300"] is not None, "camera: not taken away, or took another")
    check("camera" in [e for e in ns.OPTIONS.keys()] and ns.OPTIONS.camera is False, "camera: on by default")


def xpcolor():
    """Better Forever XP in the game's own colors: its neon blue and violet deeper, its steel bronze, its empty track the dark
    ground of the game's panels; gold and reputation colors as they are; off out of the box"""
    L = runtime()
    g = L.globals()
    g.WindwardUIDB = L.eval("{ schema = 2, opt = {} }")
    ns = load(L)
    import colorsys
    def tint(c):
        return tuple(ns.xpTint(*c))
    def sat(c):
        return colorsys.rgb_to_hsv(*c)[1]
    blue, violet, steel, track, gold, green = (0.11, 0.31, 0.90), (0.64, 0.36, 0.77), (0.40, 0.47, 0.58), (0.055, 0.077, 0.12), (0.97, 0.82, 0.37), (0, 0.6, 0.1)
    b = tint(blue)
    check(sat(b) < sat(blue) and b[2] > b[0] and b[2] > 0.5, "xp color: rested not a deep blue")
    v = tint(violet)
    check(v[0] > v[1] and v[2] > v[1] and sat(v) < sat(violet), "xp color: not rested not a violet")
    s = tint(steel)
    check(s[0] > s[1] > s[2], "xp color: steel not bronze")
    t = tint(track)
    check(t[0] > t[2] and max(t) < 0.13, "xp color: empty track not a dark warm ground")
    check(tint(gold) == gold and tint(green) == green, "xp color: quest gold or a reputation color changed")
    check(ns.OPTIONS.xpcolor is False, "xp color: on out of the box")


UPDATE_FILES = None


def update():
    """a new version the updater has ready: one card, once, at a quiet moment; one press saves the wish and reloads; the next
    load finishes or says what is wrong; silenced with /windward updates off; other players' versions only through addon messages"""
    def boot(db, companion=None, version=None):
        L = runtime()
        g = L.globals()
        if version:
            g.VERSION = version
        L.execute("""
          RELOADS, SENT, TICKERS = 0, {}, {}
          C_UI.Reload = function() RELOADS = RELOADS + 1 end
          C_ChatInfo = { SendAddonMessage = function(p, m, c) SENT[#SENT + 1] = c .. ":" .. m end, RegisterAddonMessagePrefix = function() end }
          function IsInGuild() return true end
          function time() return 1000 end
          local nt = C_Timer.NewTicker
          C_Timer.NewTicker = function(s, f) TICKERS[#TICKERS + 1] = f; return nt(s, f) end
        """)
        g.WindwardUIDB = L.eval(db)
        if companion:
            L.execute("WindwardUI_CompanionData = " + companion)
        ns = load(L, only=UPDATE_FILES)
        for e in (("ADDON_LOADED", "WindwardUI"), ("PLAYER_LOGIN",)):
            g.fire(*e)
        g.tick()
        return L, g, ns

    def seconds(L, n):
        L.execute("for _ = 1, %d do for _, f in ipairs(TICKERS) do f() end end" % n)

    def card(g):
        c = g.WindwardUIUpdate
        return c is not None and c.IsShown(c)

    newer = "99.0.0"
    ready = '{ v = 1, installed = "%s", latest = "%s", ready = true, notes = { "Brighter fires" } }' % (VERSION, newer)
    # nothing known: no card, and no word
    L, g, ns = boot("{ schema = 2, opt = {} }")
    seconds(L, 8)
    check(not card(g) and ns.updateReady() is None, "update: a card with nothing to install")
    check(any(s.startswith("GUILD:v=") for s in g.SENT.values()), "update: version not told to the guild by addon message")
    # ready: the card, once, after a few quiet seconds
    L, g, ns = boot("{ schema = 2, opt = {} }", ready)
    seconds(L, 2)
    check(not card(g), "update: card at once, not at a quiet moment")
    seconds(L, 6)
    check(card(g), "update: no card for a ready version")
    check(newer in g.WindwardUIUpdate.title.GetText(g.WindwardUIUpdate.title), "update: card does not say which version")
    # one press: the wish saved, one reload
    g.WindwardUIUpdate.go.Act(g.WindwardUIUpdate.go)
    check(g.WindwardUIDB.update and g.WindwardUIDB.update.want == newer and g.RELOADS == 1, "update: the button does not save the wish and reload")
    # silenced
    L, g, ns = boot("{ schema = 2, opt = { updates = false } }", ready)
    seconds(L, 10)
    check(not card(g), "update: card while silenced")
    g.SlashCmdList.WINDWARDUI("update")
    check(card(g), "update: /windward update does not show it while silenced")
    # the reload after the press, before the updater put it in place, then once it has: once more, at most twice
    want = '{ schema = 2, opt = {}, update = { want = "%s", tries = 0, at = 990 } }' % newer
    L, g, ns = boot(want, ready.replace('installed = "%s"' % VERSION, 'installed = "%s"' % newer))
    g.tick()
    check(g.RELOADS == 1 and g.WindwardUIDB.update.tries == 1, "update: not reloaded once more into the new version")
    L, g, ns = boot(want.replace("tries = 0", "tries = 2"), ready.replace('installed = "%s"' % VERSION, 'installed = "%s"' % newer))
    g.tick()
    check(g.RELOADS == 0, "update: reloads without end")
    # arrived
    L, g, ns = boot('{ schema = 2, opt = {}, update = { want = "%s", tries = 1, at = 990 } }' % VERSION)
    g.tick()
    check(g.WindwardUIDB.update is None and any("updated to" in s for s in g.CHAT.values()), "update: arrival not said, or the wish kept")
    # never arrived (no updater): said once, the wish dropped
    L, g, ns = boot('{ schema = 2, opt = {}, update = { want = "%s", tries = 0, at = 100 } }' % newer)
    g.tick()
    check(g.WindwardUIDB.update is None and any("updater running" in s for s in g.CHAT.values()), "update: a lost update not said")
    # a newer version heard from another player: said once, in this window, never sent anywhere
    L, g, ns = boot("{ schema = 2, opt = {} }")
    n = len(g.CHAT)
    for _ in range(3):
        g.fire("CHAT_MSG_ADDON", "WindwardUI", "v=" + newer, "GUILD", "Someone")
    check(len(g.CHAT) == n + 1 and newer in g.CHAT[len(g.CHAT)], "update: a newer version from another player said not once")
    g.fire("CHAT_MSG_ADDON", "WindwardUI", "v=0.1", "GUILD", "Someone")
    check(len(g.CHAT) == n + 1, "update: an older version said")


for part in (package, whole, fonts, settings, autopilot, codes, visible, layers, bus, camp, legible, comfort, solver, camera, update, xpcolor):
    n = len(fails)
    part()
    print(("ok   " if len(fails) == n else "BAD  ") + part.__name__)
if fails:
    print(len(fails), "problems")
sys.exit(1 if fails else 0)
