"""The addon played, not only loaded: scenes in a simulated game (tests/world.lua) on many screens, with a controller and
with mouse and keyboard, with and without EllesmereUI. Every scene is watched the whole time for what a player would see
go wrong (world.lua: jumps, pops, covers, off the screen, blocked in a fight, chat sent, errors, flapping).

python tests/scenes.py          (also run by tests/run.py)
python tests/scenes.py -v       says what each scene saw
"""
import os, random, re, sys
from lupa import lua51 as lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "WindwardUI")
VERBOSE = "-v" in sys.argv
fails = []


def read(*p):
    return open(os.path.join(*p), encoding="utf-8").read()


TOC = read(ADDON, "WindwardUI.toc")
LUA = [l.strip() for l in TOC.splitlines() if l.strip().endswith(".lua")]
VERSION = re.search(r"^## Version: (\S+)", TOC, re.M).group(1)
WOW, WORLD = read(ROOT, "tests", "wow.lua"), read(ROOT, "tests", "world.lua")
SOURCES = {f: read(ADDON, f) for f in LUA}
SCHEMA = int(re.search(r"SCHEMA\s*=\s*(\d+)", SOURCES["Store.lua"]).group(1))

# the campfire's auras (Sense.lua)
WARM, NEAR, BENEFIT = 1229739, 1283391, 1229741
# screens, in the interface's own units (as UIParent has them), and what they are in pixels
SCREENS = {"ipad 4:3": (1601, 1200, 2732, 2048), "16:9": (2133, 1200, 3840, 2160), "16:10": (1920, 1200, 2560, 1600), "21:9": (2800, 1200, 3440, 1440),
           "32:9": (4267, 1200, 5120, 1440), "phone": (2610, 1200, 2622, 1206), "deck": (1920, 1200, 1280, 800), "small 1366": (1366, 768, 1366, 768),
           "portrait-ish 5:4": (1500, 1200, 1280, 1024),
           "legion go s": (1365, 853, 1920, 1200)}  # the gamepad interface's own scale on an 8-inch 1920x1200 handheld


def check(ok, what):
    if not ok:
        fails.append(what)
        if len(fails) <= 60:
            print("FAIL", what)
    return ok


class Game:
    """One session of the game with the addon loaded."""

    def __init__(self, name, pad=False, screen="ipad 4:3", db=None, eui=True, opts=None):
        self.name = name
        L = self.L = lupa.LuaRuntime(unpack_returned_tuples=True)
        g = self.g = L.globals()
        g.VERSION = VERSION
        L.execute(WOW)
        g.ADDON_FILES = L.table_from({f: True for f in LUA})
        L.execute(WORLD)
        g.PAD = pad
        W, H, pw, ph = SCREENS[screen]
        g.screen(W, H, pw, ph)
        if eui:
            self.chatCfg = g.ellesmereChat()
        g.WindwardUIDB = L.eval(db) if db else L.table_from({"schema": SCHEMA})
        if opts:
            g.WindwardUIDB.opt = L.table_from(opts)
        ns = self.ns = L.table()
        loader = L.eval("function(s, n, ns) local f = assert(loadstring(s, n)); f('WindwardUI', ns) end")
        self.log = []
        keep = self.log
        for f in LUA:
            loader(SOURCES[f], f, ns)
            if f == "Core.lua":  # everything said, from the start (the saved log keeps only the last lines)
                plog = ns.plog
                ns.plog = lambda m: (keep.append((g.NOW, str(m))), plog(m))[1]
        for e in (("ADDON_LOADED", "WindwardUI"), ("PLAYER_LOGIN",), ("PLAYER_ENTERING_WORLD", True, False)):
            g.fire(*e)
        self.run(8)  # arranged, and settled

    def run(self, s, fps=30):
        self.g.run(s, fps)

    def lua(self, code):
        return self.L.execute(code)

    # what went wrong, said once per scene
    def problems(self, allow_pops=(), allow_popins=(), allow_covers=()):
        g = self.g
        allow_popins = tuple(allow_popins) + tuple(ALWAYS_POPINS)
        out = []
        out += ["error: " + e for e in g.ERRORS.values()]
        out += ["log error: " + m for _, m in self.log if " ERR " in m]
        out += ["blocked in a fight: " + c for c in g.PROTECTED_CALLS.values()]
        out += ["sent in the player's name: " + str(list(s.values())) for s in g.SENT.values()]
        out += ["jump: " + p for p in g.POPS.values() if not any(a in p for a in allow_pops)]
        out += ["pop: " + p for p in g.POPINS.values() if not any(a in p for a in allow_popins)]
        out += ["covered: " + p for p in g.COVERS.values() if not any(a in p for a in allow_covers)]
        out += ["off screen: " + p for p in g.OFFSCREEN.values()]
        out += flapping(self.log)
        return out

    def clean(self, what="", **allow):
        for p in self.problems(**allow):
            check(False, f"{self.name}{what}: {p}")
        self.g.clearWatch()

    def frame(self, n):
        return self.g[n]

    def rect(self, f):
        r = self.g.screenRect(f)
        return None if r is None else [r[1], r[2], r[3], r[4]]

    def alpha(self, f):
        return self.g.seenAlpha(f)


# shown at once on purpose, and why
ALWAYS_POPINS = {
    "WindwardUICampLight": "the frame is there at once; what is drawn on it (dusk, glow, embers) fades up from nothing",
}


def flapping(log, window=10, most=4):
    """the same two things said back and forth: something that cannot make up its mind"""
    out = []
    msgs = [(t, re.sub(r"[\d.]+", "#", m)) for t, m in log]
    for i in range(len(msgs)):
        t0, a = msgs[i]
        n = sum(1 for t, m in msgs[i:] if m == a and t - t0 <= window)
        if n > most and not a.startswith("on something"):
            out.append(f"flapping: '{a}' {n} times in {window} s")
            break
    return out


def overlap(a, b, by=1):
    return a and b and a[0] < b[2] - by and b[0] < a[2] - by and a[1] < b[3] - by and b[1] < a[3] - by


def inside(a, b, by=1):
    return a and b and a[0] >= b[0] - by and a[1] >= b[1] - by and a[2] <= b[2] + by and a[3] <= b[3] + by


def text(f):
    return re.sub(r"\|c\w{8}|\|r", "", str(f.GetText(f) or ""))


# ---------------------------------------------------------------------------------------------------------------------
# Scenes
# ---------------------------------------------------------------------------------------------------------------------
def smoke():
    for screen in SCREENS:
        for pad in (False, True):
            for eui in (True, False):
                G = Game(f"start {screen} {'pad' if pad else 'kbm'}{' eui' if eui else ''}", pad, screen, eui=eui)
                G.run(30)
                G.clean()


def sit(G, others=(("Ana", 4), ("Bram", 7), ("Cole", 9))):
    """to a fire with others around it, and down by it"""
    g = G.g
    g.aura("player", NEAR)
    people = {}
    for n, yards in others:
        tok = g.addPlayer(n, G.L.table_from({"range": yards}))[0]
        g.aura(tok, NEAR)
        people[n] = tok
    G.run(1)
    g.aura("player", WARM, G.L.table_from({"expirationTime": g.NOW + 60, "duration": 60}))
    G.run(3)
    return people


def names(G):
    card = G.g.WindwardUICamp
    return sorted(text(b) for b in card.people.values() if b.IsVisible(b))


def camp():
    for screen in SCREENS:
        for pad in (False, True):
            for eui in (True, False):
                one_fire(screen, pad, eui)
    welcome()
    gifts()


def count(t):
    return len(list(t.values()))


def one_fire(screen, pad, eui):
    name = f"fire {screen} {'pad' if pad else 'kbm'}{' eui' if eui else ''}"
    G = Game(name, pad, screen, eui=eui, opts={"camp": True, "rest": True, "prompt": True, "rested": True})
    g = G.g
    W, H = SCREENS[screen][:2]
    chat0 = G.rect(g.ChatFrame1)
    G.clean(" before")
    # a passer-by, someone close who is not at the fire, an enemy: never on the card
    tok = g.addPlayer("Passerby", G.L.table_from({"range": 25}))[0]
    g.aura(tok, NEAR)
    g.addPlayer("Stranger", G.L.table_from({"range": 6}))
    g.addPlayer("Foe", G.L.table_from({"range": 5, "friend": False, "enemy": True}))
    sit(G)
    card = g.WindwardUICamp
    check(card is not None and card.IsVisible(card) and G.alpha(card) > 0.95, f"{name}: no card while sitting")
    r = G.rect(card)
    check(r and abs((r[0] + r[2]) / 2 - W / 2) <= 2, f"{name}: card not in the middle {r}")
    check(inside(r, [0, 0, W, H]), f"{name}: card off the screen {r}")
    check(names(G) == ["Ana", "Bram", "Cole"], f"{name}: people on the card {names(G)}")
    # everything but the chat and the card has gone
    for n in ("EllesmereUIPlayerAuraBars_Buffs", "Minimap", "GamepadMainActionBarFrame", "EllesmereUIUnitFrames_Player", "ObjectiveTrackerFrame",
              "MicroMenuContainer", "TalentMicroButtonAlert", "HELP_TIP"):
        check(G.alpha(g[n]) < 0.05, f"{name}: {n} still there by the fire ({G.alpha(g[n]):.2f})")
    check(G.alpha(g.ChatFrame1) > 0.9, f"{name}: the chat faded by the fire")
    chat = G.rect(g.ChatFrame1)
    if eui:
        check(chat[2] - chat[0] > (chat0[2] - chat0[0]) * 1.05, f"{name}: the chat did not grow {chat0} -> {chat}")
        check(abs((chat[0] + chat[2]) / 2 - W / 2) <= 3, f"{name}: the chat is not in the middle {chat}")
        check(inside(chat, [0, 0, W, H]), f"{name}: the chat off the screen {chat}")
        for o in (g.ChatFrame1, g.GeneralDockManager, g.ChatFrame1EditBox, g.ECHAT_PANEL):
            check(not overlap(G.rect(o), r), f"{name}: the card is on the chat ({o.GetDebugName(o)})")
    # the card's own parts are on it, and on nothing else of it
    parts = [b for b in list(card.buttons.values()) + list(card.people.values()) if b.IsVisible(b)]
    for i, a in enumerate(parts):
        check(inside(G.rect(a), r), f"{name}: {text(a)} sticks out of the card")
        for b in parts[i + 1:]:
            check(not overlap(G.rect(a), G.rect(b)), f"{name}: {text(a)} on {text(b)}")
    # tooltips over the card go; its own stay
    tip = g.GameTooltip
    tip.SetOwner(tip, g.EllesmereUIPlayerAuraBars_Buffs, "ANCHOR_NONE")
    tip.ClearAllPoints(tip)
    tip.SetPoint(tip, "CENTER", card, "CENTER", 0, 0)
    tip.Show(tip)
    G.run(0.3)
    check(not tip.IsShown(tip), f"{name}: a buff's tooltip stays over the card")
    odd = G.lua("local t = CreateFrame('Frame', nil, UIParent); t:SetFrameStrata('TOOLTIP'); t:SetSize(200, 60); t:SetPoint('CENTER', WindwardUICamp, 'TOP', 0, -20); return t")
    G.run(0.3)
    check(not odd.IsShown(odd), f"{name}: an unnamed tooltip stays over the card")
    G.run(1)
    G.clean(" sitting", allow_popins=("GameTooltip", "Frame"))
    if pad:
        check(card.seated, f"{name}: the card is not in hand while sitting")
        g.EMOTES = G.L.table()
        before = count(g.GAME_GOT)
        g.press("PADDDOWN"); g.press("PADDRIGHT"); g.press("PAD1")
        got = [list(e.values()) for e in g.EMOTES.values()]
        check(len(got) == 1 and got[0][0] == "CHEER" and got[0][1] in ("Ana", "Bram", "Cole"), f"{name}: D-pad right, A did {got}")
        check(count(g.GAME_GOT) == before, f"{name}: the game got the D-pad or A while the card had them")
        for b in ("PAD3", "PAD2", "PADRTRIGGER"):
            n0 = count(g.GAME_GOT)
            g.press(b)
            check(count(g.GAME_GOT) == n0 + 1, f"{name}: {b} did not reach the game while sitting")
        check(card.seated and card.IsVisible(card), f"{name}: B or another button let go of the card while sitting")
    else:
        # with the mouse: a name, then what to do
        card.people[2].Act(card.people[2])
        card.buttons[4].Act(card.buttons[4])
        got = [list(e.values()) for e in g.EMOTES.values()]
        check(bool(got) and got[-1][0] == "BOW" and got[-1][1] == card.who, f"{name}: Bow did {got}")
    # nothing is ever said for the player; the greeting is written, and sent by the player
    g.OPENED = G.L.table()
    for b in card.buttons.values():
        if b.IsVisible(b) and text(b) == "Say hi":
            b.Act(b)
    opened = list(g.OPENED.values())
    check(len(opened) == 1 and opened[0].startswith("/s Hi "), f"{name}: Say hi opened {opened}")
    check(not count(g.SENT), f"{name}: something was sent in the player's name")
    # standing up: all of it back, the chat where it was
    g.unaura("player", WARM)
    g.unaura("player", NEAR)
    g.WORLD.moving = True
    G.run(1)
    g.WORLD.moving = False
    G.run(8)
    check(not card.IsVisible(card) or G.alpha(card) < 0.05, f"{name}: the card stays after standing up")
    for n in ("EllesmereUIPlayerAuraBars_Buffs", "Minimap", "GamepadMainActionBarFrame", "ObjectiveTrackerFrame", "TalentMicroButtonAlert", "HELP_TIP"):
        check(G.alpha(g[n]) > 0.95, f"{name}: {n} not back after standing up ({G.alpha(g[n]):.2f})")
    now = G.rect(g.ChatFrame1)
    check(all(abs(a - b) <= 1 for a, b in zip(now, chat0)), f"{name}: the chat not back where it was {chat0} -> {now}")
    G.clean(" standing up")
    # a fight by the fire: all back at once, nothing the game would block
    sit(G, ())
    G.run(2)
    g.combat(True)
    G.run(0.5)
    check(not card.IsVisible(card), f"{name}: the card stays in a fight")
    for n in ("GamepadMainActionBarFrame", "EllesmereUIUnitFrames_Player"):
        check(G.alpha(g[n]) > 0.95, f"{name}: {n} not back at once in a fight ({G.alpha(g[n]):.2f})")
    G.run(3)
    g.combat(False)
    G.run(3)
    G.clean(" in a fight", allow_popins=("WindwardUICamp",))


def welcome():
    for pad in (True, False):
        name = f"welcome {'pad' if pad else 'kbm'}"
        G = Game(name, pad, opts={"camp": True})
        g = G.g
        sit(G)
        card = g.WindwardUICamp
        check(not card.welcome.IsVisible(card.welcome), f"{name}: someone who was there first is welcomed")
        G.run(6)
        dan = g.addPlayer("Dana", G.L.table_from({"range": 5}))[0]
        g.aura(dan, NEAR)
        G.run(2)
        check(card.welcome.IsVisible(card.welcome) and "Dana" in text(card.welcome), f"{name}: no welcome for someone who came")
        check(G.ns.campNewcomer() == "Dana", f"{name}: newcomer is {G.ns.campNewcomer()}")
        # the newest only: someone else comes, and then walks off
        eve = g.addPlayer("Eve", G.L.table_from({"range": 5}))[0]
        g.aura(eve, NEAR)
        G.run(2)
        check(G.ns.campNewcomer() == "Eve", f"{name}: the newest is not offered ({G.ns.campNewcomer()})")
        g.removeUnit(eve)
        G.run(5)
        check(G.ns.campNewcomer() is None and not card.welcome.IsVisible(card.welcome), f"{name}: welcome for someone gone, or not the newest ({G.ns.campNewcomer()})")
        # one press, once
        fen = g.addPlayer("Fen", G.L.table_from({"range": 5}))[0]
        g.aura(fen, NEAR)
        G.run(2)
        g.EMOTES = G.L.table()
        if pad:
            kept = g.press("PAD4")
            check(kept is not None, f"{name}: Y reached the game while it welcomed")
        else:
            card.welcome.Act(card.welcome)
        got = [list(e.values()) for e in g.EMOTES.values()]
        check(got == [["WELCOME", "Fen"]], f"{name}: welcome did {got}")
        G.run(2)
        check(G.ns.campNewcomer() is None and not card.welcome.IsVisible(card.welcome), f"{name}: welcome offered again")
        # greeted by hand: not offered
        gil = g.addPlayer("Gil", G.L.table_from({"range": 5}))[0]
        g.aura(gil, NEAR)
        G.run(0.5)
        g.fire("CHAT_MSG_TEXT_EMOTE", "You wave at Gil.", "Windward")
        G.run(2)
        check(G.ns.campNewcomer() is None, f"{name}: welcome offered after waving by hand")
        # gone and back: greeted is greeted
        g.removeUnit(fen)
        G.run(2)
        fen = g.addPlayer("Fen", G.L.table_from({"range": 5}))[0]
        g.aura(fen, NEAR)
        G.run(2)
        check(G.ns.campNewcomer() is None, f"{name}: someone greeted offered again on coming back")
        # who only walks by is not a newcomer
        hal = g.addPlayer("Hal", G.L.table_from({"range": 30}))[0]
        g.aura(hal, NEAR)
        G.run(2)
        check(G.ns.campNewcomer() is None, f"{name}: a passer-by is offered")
        # after a while it is no news
        ivy = g.addPlayer("Ivy", G.L.table_from({"range": 5}))[0]
        g.aura(ivy, NEAR)
        G.run(25)
        check(G.ns.campNewcomer() is None, f"{name}: welcome still offered after 25 s")
        if pad:
            n0 = count(g.GAME_GOT)
            g.press("PAD4")
            check(count(g.GAME_GOT) == n0, f"{name}: Y opened the buffs by the fire")
            g.press("PAD3")
            check(count(g.GAME_GOT) == n0 + 1, f"{name}: X kept from the game by the fire")
        G.clean("")


def gifts():
    for screen in ("ipad 4:3", "32:9", "small 1366"):
        for many in (0, 1, 3, 6, 12, 40):
            name = f"gifts {many} {screen}"
            G = Game(name, True, screen, opts={"camp": True})
            g = G.g
            W, H = SCREENS[screen][:2]
            sit(G)
            g.aura("player", BENEFIT, G.L.table_from({"name": "Camp Benefits", "expirationTime": g.NOW + 3600, "duration": 3600}))
            # what someone else casts, and one's own food, are not the fire's
            g.aura("player", 5, G.L.table_from({"name": "Fortitude", "sourceUnit": "nameplate1", "expirationTime": g.NOW + 1800, "duration": 1800}))
            g.aura("player", 6, G.L.table_from({"name": "Well Fed", "sourceUnit": "player", "isFromPlayerOrPlayerPet": True, "expirationTime": g.NOW + 1800, "duration": 1800}))
            for i in range(many):
                g.aura("player", 900000 + i, G.L.table_from({"name": f"Hearth Gift {i} with a long name" if i % 3 == 0 else f"Ember {i}",
                                                             "expirationTime": g.NOW + 600 + i * 60, "duration": 1800}))
            G.run(2)
            book = g.WindwardUIDB.fireGifts
            learned = set(book.keys()) if book else set()
            check(learned == {900000 + i for i in range(many)}, f"{name}: learned {sorted(learned)[:5]} ({len(learned)})")
            card = g.WindwardUICamp
            r = G.rect(card)
            check(inside(r, [0, 0, W, H]), f"{name}: the card off the screen {r}")
            shown = [e for e in card.gift.values() if e.IsVisible(e)]
            total = many + 1
            check(len(shown) == (total if total <= 21 else 20), f"{name}: {len(shown)} gifts shown of {total}")
            if total > 21:
                check(card.more.IsVisible(card.more) and text(card.more) == f"+{total - 20}", f"{name}: how many more is not said")
            rows = [b for b in list(card.people.values()) + list(card.buttons.values()) if b.IsVisible(b)]
            for i, e in enumerate(shown):
                er = G.rect(e)
                check(inside(er, r), f"{name}: a gift sticks out of the card {er} {r}")
                for b in rows:
                    check(not overlap(er, G.rect(b)), f"{name}: a gift on {text(b)}")
                for f in shown[i + 1:]:
                    check(not overlap(er, G.rect(f)), f"{name}: two gifts on each other")
            G.clean("")


def prompt():
    for screen in ("ipad 4:3", "16:9", "32:9", "small 1366", "deck"):
        for pad in (True, False):
            name = f"prompt {screen} {'pad' if pad else 'kbm'}"
            G = Game(name, pad, screen, opts={"prompt": True})
            g = G.g
            W, H = SCREENS[screen][:2]
            tok, npc, plate = g.addPlayer("Erma", G.L.table_from({"player": False, "talk": True, "range": 3, "x": W * 0.5, "y": H * 0.55}))
            g.UNITS.softinteract = npc
            G.run(0.6)
            pill = g.WindwardUIPrompt
            check(pill.IsVisible(pill) and G.alpha(pill) > 0.95, f"{name}: no prompt over someone to talk to")
            pr, plr = G.rect(pill), G.rect(plate)
            check(inside(pr, [0, 0, W, H]), f"{name}: the prompt off the screen {pr}")
            check(pr and plr and not overlap(pr, plr), f"{name}: the prompt on the name {pr} {plr}")
            fs = [r for r in pill.GetRegions(pill) if r.GetObjectType(r) == "FontString" and text(r)]
            words = [text(r) for r in fs]
            check("Talk" in words, f"{name}: the prompt says {words}")
            if pad:
                glyph = [r for r in pill.GetRegions(pill) if r.GetObjectType(r) == "Texture" and str(r.GetAtlas(r) or "").startswith("pad-")]
                check(len(glyph) == 1 and glyph[0].IsVisible(glyph[0]), f"{name}: no button picture")
                if glyph:
                    gr = G.rect(glyph[0])
                    # the button itself fills about half of its picture: it stands in the line like the word
                    cy, gh = (gr[1] + gr[3]) / 2, (gr[3] - gr[1]) * 0.52
                    ph = pr[3] - pr[1]
                    check(0.5 * ph <= gh <= 0.72 * ph, f"{name}: the button is {gh / ph:.2f} of the line")
                    check(abs(cy - (pr[1] + pr[3]) / 2) <= 1.5, f"{name}: the button is not in the middle of the line")
                    word = [r for r in fs if text(r) == "Talk"][0]
                    wr = G.rect(word)
                    right = (gr[0] + gr[2]) / 2 + (gr[2] - gr[0]) * 0.52 / 2
                    check(wr[0] >= right + 3, f"{name}: the word is on the button ({wr[0]:.0f} < {right:.0f})")
                    check(wr[2] <= pr[2] - 4, f"{name}: the word runs out of the prompt")
            else:
                check("F" in words, f"{name}: the key is not said ({words})")
            # an enemy: with a controller only
            g.UNITS.softinteract = None
            foe = g.addPlayer("Wolf", G.L.table_from({"player": False, "friend": False, "enemy": True, "range": 3}))[1]
            g.UNITS.softinteract = foe
            G.run(0.6)
            if pad:
                check(pill.IsVisible(pill) and "Attack" in [text(r) for r in pill.GetRegions(pill) if r.GetObjectType(r) == "FontString"], f"{name}: no Attack")
            else:
                check(not pill.IsVisible(pill) or G.alpha(pill) < 0.05, f"{name}: Attack with the mouse")
            # a fight: gone
            g.UNITS.softinteract = npc
            G.run(0.6)
            g.combat(True)
            G.run(0.6)
            check(not pill.IsVisible(pill) or G.alpha(pill) < 0.05, f"{name}: the prompt in a fight")
            g.combat(False)
            g.UNITS.softinteract = None
            G.run(1)
            check(not pill.IsVisible(pill), f"{name}: the prompt stays with no one there")
            # LB and RB held: what the other buttons do
            if pad:
                g.DOWN.PADLSHOULDER = True
                g.DOWN.PADRSHOULDER = True
                G.run(0.5)
                keys = g.WindwardUIShortcuts
                check(keys is not None and keys.IsVisible(keys) and G.alpha(keys) > 0.95, f"{name}: no shortcuts while LB and RB are held")
                if keys is not None:
                    check(inside(G.rect(keys), [0, 0, W, H]), f"{name}: the shortcuts off the screen")
                g.DOWN.PADLSHOULDER = None
                g.DOWN.PADRSHOULDER = None
                G.run(0.5)
                check(keys is None or not keys.IsVisible(keys), f"{name}: the shortcuts stay")
            G.clean("")


def sight():
    """the one the button is for is seen: what the interact button would do stands over their name, wherever and however
    large their nameplate addon draws it, never on it. The game does not let addons measure nameplates: the world here
    does not either."""
    for screen in ("deck", "16:9", "ipad 4:3"):
        name = f"sight {screen}"
        G = Game(name, True, screen, opts={"prompt": True})
        g = G.g
        W, H = SCREENS[screen][:2]
        # how large letters are drawn on screen: their size times every scale they are drawn at
        drawn = G.L.eval("""function(f) local best = 0
          local function one(r) if r:GetObjectType() == 'FontString' and (r:GetText() or '') ~= '' then
            local _, s = r:GetFont(); best = math.max(best, s * r:GetEffectiveScale()) end end
          if f:GetObjectType() == 'FontString' then one(f) else for _, r in ipairs({ f:GetRegions() }) do one(r) end end
          return best end""")
        for i, (x, y, scale, font) in enumerate(((0.5, 0.62, 1, 14), (0.3, 0.4, 0.55, 10), (0.7, 0.8, 1.4, 18))):
            tok, foe, plate = g.addPlayer("Wolf %d" % i, G.L.table_from({"player": False, "friend": False, "enemy": True, "range": 3,
                                                                          "label": True, "x": W * x, "y": H * y,
                                                                          "scale": scale, "font": font}))
            g.UNITS.softinteract = foe
            G.run(0.6)
            pill = g.WindwardUIPrompt
            pr, lr = G.rect(pill), G.rect(plate.label)
            check(pill.IsVisible(pill) and G.alpha(pill) > 0.95, f"{name} {i}: no prompt")
            check(pr and lr and not overlap(pr, lr) and not overlap(pr, G.rect(plate)), f"{name} {i}: Attack on the enemy's name or bar {pr} {lr}")
            check(pr and lr and pr[1] >= lr[3] - 1 and pr[1] - lr[3] < 20, f"{name} {i}: Attack not just over the name {pr} {lr}")
            said, named = drawn(pill), drawn(plate.label)
            check(named > 0 and abs(said / named - 1) < 0.05, f"{name} {i}: Attack drawn {said:.1f} high, the name {named:.1f}: not as large")
            g.UNITS.softinteract = None
            g.removeUnit(tok)
            G.run(1)
        G.clean("")


def autopad():
    """switching between keyboard and controller reloads the interface: never by surprise. The first press of the other
    device says it will happen; a press after that, once it could be read, does it. Unanswered, it goes away."""
    for pad in (False, True):
        name = f"autopad {'to keyboard' if pad else 'to controller'}"
        G = Game(name, pad, opts={"autopad": True})
        g = G.g
        G.lua("""RELOADS, STYLE = 0, nil
          C_UI.Reload = function() RELOADS = RELOADS + 1 end
          SetCVar = function(k, v) if k == 'InputDeviceInterfaceStyle' then STYLE = v end end""")
        def other():
            if pad:
                g.key("W")
            else:
                g.press("PAD1")
        def notice():
            n = g.WindwardUISwitch
            return n is not None and n.IsVisible(n) and G.alpha(n) > 0.9
        other()
        G.run(0.3)
        check(g.RELOADS == 0, f"{name}: reloaded at the first press, without a word")
        check(notice(), f"{name}: nothing says the interface will reload")
        said = " ".join(str(r.GetText(r)) for r in g.WindwardUISwitch.GetRegions(g.WindwardUISwitch) if r.GetObjectType(r) == "FontString") if notice() else ""
        check("reload" in said.lower() and ("keyboard" if pad else "controller") in said.lower(), f"{name}: the notice does not say what happens: {said!r}")
        other()
        check(g.RELOADS == 0, f"{name}: reloaded before the notice could be read")
        G.run(1.5)
        other()
        check(g.RELOADS == 1 and g.STYLE == ("0" if pad else "1"), f"{name}: no switch on the press after the notice ({g.RELOADS}, {g.STYLE})")
        G.clean("")
        # unanswered: it goes away, and the next press says it again
        G = Game(name + " unanswered", pad, opts={"autopad": True})
        g = G.g
        G.lua("RELOADS = 0; C_UI.Reload = function() RELOADS = RELOADS + 1 end")
        other()
        G.run(30)
        check(not notice() and g.RELOADS == 0, f"{name}: the notice stays, or reloads by itself")
        other()
        G.run(0.3)
        check(notice() and g.RELOADS == 0, f"{name}: no notice again after it went away")
        G.clean("")


def rest():
    for pad in (True, False):
        name = f"rest {'pad' if pad else 'kbm'}"
        G = Game(name, pad, opts={"rest": True})
        g = G.g
        FIGHT = ("EllesmereUIPlayerAuraBars_Buffs", "EllesmereUIUnitFrames_Player", "GamepadMainActionBarFrame")
        g.WORLD.resting = True
        g.fire("PLAYER_UPDATE_RESTING")
        G.run(0.3)
        check(all(G.alpha(g[n]) > 0.9 for n in FIGHT), f"{name}: gone at once on coming into an inn")
        G.run(8)
        for n in FIGHT:
            check(G.alpha(g[n]) < 0.05, f"{name}: {n} still there in an inn ({G.alpha(g[n]):.2f})")
        for n in ("Minimap", "ObjectiveTrackerFrame", "ChatFrame1", "MicroMenuContainer"):
            check(G.alpha(g[n]) > 0.95, f"{name}: {n} went in an inn")
        # someone hostile: all back, quickly
        g.addPlayer("Thug", G.L.table_from({"player": False, "friend": False, "enemy": True, "range": 8}))
        g.UNITS.target = g.UNITS["nameplate" + str(len(list(g.UNITS.keys())) - 1)] or g.UNITS.player
        g.UNITS.target = list(g.UNITS.values())[-1]
        g.fire("PLAYER_TARGET_CHANGED")
        G.run(0.4)
        for n in FIGHT:
            check(G.alpha(g[n]) > 0.95, f"{name}: {n} not back for an enemy ({G.alpha(g[n]):.2f})")
        g.UNITS.target = None
        g.fire("PLAYER_TARGET_CHANGED")
        G.run(8)
        # a fight: all back at once
        g.combat(True)
        G.run(0.05)
        for n in FIGHT:
            check(G.alpha(g[n]) > 0.95, f"{name}: {n} not back at once in a fight ({G.alpha(g[n]):.2f})")
        g.combat(False)
        g.WORLD.resting = False
        g.fire("PLAYER_UPDATE_RESTING")
        G.run(3)
        for n in FIGHT:
            check(G.alpha(g[n]) > 0.95, f"{name}: {n} not back on leaving")
        G.clean("")


def screens():
    """another screen, another size of the interface: everything goes to its new place without a jump"""
    order = list(SCREENS)
    for pad in (True, False):
        G = Game(f"screens {'pad' if pad else 'kbm'}", pad, order[0], opts={"rest": True, "rested": True, "prompt": True, "camp": True})
        g = G.g
        for s in order[1:] + order[:1]:
            W, H, pw, ph = SCREENS[s]
            g.screen(W, H, pw, ph)
            g.fire("DISPLAY_SIZE_CHANGED")
            G.run(6)
            G.clean(f" to {s}")
            for n in ("ChatFrame1", "GamepadMainActionBarFrame", "Minimap", "ObjectiveTrackerFrame"):
                r = G.rect(g[n])
                check(r and inside(r, [0, 0, W, H], 2), f"screens {'pad' if pad else 'kbm'} {s}: {n} off the screen {r}")
        # the controller and back
        g.PAD = not pad
        g.fire("PLAYER_ENTERING_WORLD", False, True)
        G.run(8)
        G.clean(" device changed")


# ---------------------------------------------------------------------------------------------------------------------
# Fuzz: a long random session (FUZZ=n runs, 24 by default); afterwards nothing broken, nothing left over, nothing half seen
# ---------------------------------------------------------------------------------------------------------------------
OPTIONS = ["layout", "xptop", "focus", "map", "fonts", "windows", "padbags", "sheathe", "chatkey", "route", "prompt", "room", "rest", "rested", "camp",
           "bezel", "wide", "comfort"]
COMMANDS = ["", "help", "layout", "fonts on", "fonts off", "rest", "comfort off", "comfort on", "margin 40", "margin 0", "restore", "undo", "hide", "hide",
            "weapon", "refresh", "news", "screens", "rested on", "camp on", "fire", "nonsense"]
BUTTONS = ["PAD1", "PAD2", "PAD3", "PAD4", "PADDUP", "PADDDOWN", "PADDLEFT", "PADDRIGHT", "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER"]
# what a global the addon may make is called
# what the test itself makes
TEST_GLOBALS = {"GameMenuFrame", "StaticPopup1", "LootFrame", "ContainerFrame1"}
GLOBALS_OK = re.compile(r"^(WindwardUI\w*|BINDING_\w+|SLASH_\w+|GetMinimapShape|WindwardUIDB|WindwardUICharDB)$")


def fuzz(runs=None, actions=70):
    runs = runs or int(os.environ.get("FUZZ", "24"))
    seeds = [int(s) for s in os.environ["FUZZ_SEED"].split(",")] if os.environ.get("FUZZ_SEED") else range(runs)
    for seed in seeds:
        rnd = random.Random(seed)
        screen = rnd.choice(list(SCREENS))
        pad, eui = rnd.random() < 0.5, rnd.random() < 0.6
        opts = {k: rnd.random() < 0.6 for k in OPTIONS}
        name = f"fuzz {seed} {screen} {'pad' if pad else 'kbm'}{' eui' if eui else ''}"
        G = Game(name, pad, screen, eui=eui, opts=opts)
        g, ns, L = G.g, G.ns, G.L
        before = set(g.keys())
        others = []
        windows = []
        for step in range(actions):
            a = rnd.randrange(14)
            if os.environ.get("FUZZ_SEED") and VERBOSE:
                print(f"  {g.NOW:7.2f} step {step} action {a}")
            try:
                if a == 0:
                    k = rnd.choice(OPTIONS)
                    ns.set(k, rnd.random() < 0.5)
                elif a == 1:
                    sit(G, ())
                elif a == 2:
                    g.unaura("player", WARM); g.unaura("player", NEAR); g.unaura("player", BENEFIT)
                    g.WORLD.moving = True
                elif a == 3:
                    tok = g.addPlayer(f"P{step}", L.table_from({"range": rnd.choice([3, 8, 15, 30])}))[0]
                    if rnd.random() < 0.7:
                        g.aura(tok, NEAR)
                    others.append(tok)
                elif a == 4 and others:
                    g.removeUnit(others.pop(rnd.randrange(len(others))))
                elif a == 5:
                    g.combat(not g.COMBAT)
                elif a == 6:
                    s = rnd.choice(list(SCREENS))
                    W, H, pw, ph = SCREENS[s]
                    g.screen(W, H, pw, ph)
                    g.fire("DISPLAY_SIZE_CHANGED")
                elif a == 7:
                    g.press(rnd.choice(BUTTONS), rnd.choice([None, 0.2, 0.6]))
                elif a == 8:
                    tip = g.GameTooltip
                    if tip.IsShown(tip):
                        tip.Hide(tip)
                    else:
                        tip.SetOwner(tip, rnd.choice([g.UIParent, g.Minimap, g.EllesmereUIPlayerAuraBars_Buffs]), "ANCHOR_NONE")
                        tip.ClearAllPoints(tip)
                        tip.SetPoint(tip, "CENTER", g.UIParent, "BOTTOMLEFT", rnd.uniform(0, 1600), rnd.uniform(0, 1200))
                        tip.Show(tip)
                elif a == 9:
                    n = rnd.choice(["GameMenuFrame", "StaticPopup1", "LootFrame", "ContainerFrame1"])
                    f = g[n] or G.lua(f"local f = CreateFrame('Frame', '{n}', UIParent); f:SetSize(380, 420); f:SetPoint('CENTER'); f:SetFrameStrata('DIALOG'); f:Hide(); return f")
                    if f.IsShown(f):
                        f.Hide(f)
                    else:
                        f.Show(f)
                        windows.append(f)
                elif a == 10:
                    g.SlashCmdList.WINDWARDUI(rnd.choice(COMMANDS))
                elif a == 11:
                    g.WORLD.resting = not g.WORLD.resting
                    g.fire("PLAYER_UPDATE_RESTING")
                elif a == 12:
                    t = rnd.choice(["target", "softinteract", "softenemy"])
                    g.UNITS[t] = rnd.choice([None, g.UNITS[others[0]] if others else None,
                                             L.table_from({"name": "Mob", "enemy": True, "range": 4}), L.table_from({"name": "Vendor", "talk": True, "range": 3})])
                    g.fire("PLAYER_TARGET_CHANGED")
                elif a == 13:
                    g.aura("player", 900000 + step, L.table_from({"name": f"Gift {step}", "expirationTime": g.NOW + 600, "duration": 600}))
                g.WORLD.moving = False if a != 2 else True
                G.run(rnd.choice([0.05, 0.2, 0.5, 1, 2.5]))
            except Exception as e:  # an error in the test itself
                check(False, f"{name}: step {step} action {a}: {e}")
                break
        # every part still running
        for part in ("arranging", "camp", "chat", "rest", "prompt", "room", "stage", "looking", "buttons"):
            check(not ns.stopped(part), f"{name}: {part} stopped after errors")
        # nothing the addon is not meant to make
        made = {k for k in set(g.keys()) - before if isinstance(k, str)}
        made = {k for k in made if not GLOBALS_OK.match(k) and k not in TEST_GLOBALS and not re.match(r"^NamePlate\d+$", k)}  # plates: the world's
        check(not made, f"{name}: globals made: {sorted(made)[:8]}")
        # all off, all over: every frame back as it was, nothing left half seen
        g.combat(False)
        G.run(0.5)  # a page asked for at the last step opens 0.2 s later
        for w in windows + [g.WindwardUIOptions]:
            if w is not None:
                w.Hide(w)
        for k in OPTIONS:
            if k not in ("layout", "wide", "comfort", "room"):
                ns.set(k, False)
        g.unaura("player", WARM); g.unaura("player", NEAR); g.unaura("player", BENEFIT)
        g.WORLD.resting = False
        g.UNITS.target = None
        g.UNITS.softinteract = None
        tip = g.GameTooltip
        tip.Hide(tip)
        g.fire("PLAYER_UPDATE_RESTING")
        if ns.chatHidden():
            ns.toggleChat(False)
        G.run(12)
        for f in list(g.FRAMES.values()) + [g.HELP_TIP]:
            if not check(G.alpha(f) > 0.98, f"{name}: {f.GetDebugName(f)} left at {G.alpha(f):.2f} when all is over"):
                says = {k: v for k, v in ns.stage.says(f).items()}
                print(f"    says {says}, own {ns.stage.own(f)}, shown {f.IsShown(f)}, windows open {ns.windowsOpen()}, room stopped {ns.stopped('room')}")
                print("    open:", G.lua("local t = {} for _, n in ipairs(UISpecialFrames or {}) do if _G[n] and _G[n]:IsVisible() then t[#t+1] = n end end for _, n in ipairs(WindwardUI.catalog.WINDOWS) do if _G[n] and _G[n]:IsVisible() then t[#t+1] = n end end return table.concat(t, ',')"))
        for p in G.problems(allow_pops=("",), allow_popins=("",), allow_covers=("",)):
            if "'screen now" not in p:  # the fuzz changes screens often: each change is said, rightly
                check(False, f"{name}: {p}")
        g.clearWatch()


def chatfit():
    """EllesmereUI's chat is fitted to every screen like the rest: on it, clear of the ring, letters never smaller than its own"""
    for screen in SCREENS:
        for pad in (True, False):
            name = f"chat fit {screen} {'pad' if pad else 'kbm'}"
            G = Game(name, pad, screen, eui=True)
            g = G.g
            W, H = SCREENS[screen][:2]
            G.run(3)
            c, ring = G.rect(g.ChatFrame1), G.rect(g.GamepadMainActionBarFrame)
            check(inside(c, [0, 0, W, H], 2), f"{name}: chat off the screen {c}")
            if pad:
                check(not overlap(c, ring, 4), f"{name}: chat on the ring {c} {ring}")
            cfg = G.chatCfg
            check(cfg.chatFontSize >= 14, f"{name}: chat letters shrank to {cfg.chatFontSize}")
            check(cfg.chatPosition.point == "BOTTOMLEFT", f"{name}: chat not placed by the layout")
            # it stays: its own panel and tabs are never in its way (the chat walked up the screen, away from them)
            for _ in range(3):
                g.fire("DISPLAY_SIZE_CHANGED")
                G.run(8)
            now = G.rect(g.ChatFrame1)
            check(now and abs(now[1] - c[1]) <= 2 and abs(now[0] - c[0]) <= 2, f"{name}: the chat moved {c} -> {now}")
            check(now and now[1] < H * 0.25, f"{name}: the chat is not at the bottom {now}")
            # the tails of g, y and p on the last line hang below its line box: the clip reaches below the lines' edge
            fsc = g.ECHAT_SMF.FontStringContainer
            low = [p for p in fsc._points.values() if str(p[1]).startswith("BOTTOM")]
            check(low and all((p[5] or 0) <= -4 for p in low),
                  f"{name}: the last line's tails are cut at the chat's bottom edge")
            G.clean("")


def spans(timeline, gap=0.12):
    """each frame's changes, as runs of steps close together: (start, end)"""
    out = {}
    for n, ts in timeline.items():
        ts = sorted(ts.values())
        runs = [[ts[0], ts[0]]]
        for t in ts[1:]:
            if t - runs[-1][1] <= gap:
                runs[-1][1] = t
            else:
                runs.append([t, t])
        out[n] = runs
    return out


# what changes on its own clock, not the interface's: the world's light at a fire
UNISON_OWN = ("WindwardUICampLight",)


def together(name, timeline, what):
    s = {n: r for n, r in spans(timeline).items() if not any(x in n for x in UNISON_OWN)}
    if not s:
        check(False, f"{name}: nothing changed {what}")
        return
    for n, runs in s.items():
        check(len(runs) == 1, f"{name}: {n} changed {len(runs)} times {what}: " + ", ".join(f"{a:.2f}-{b:.2f}" for a, b in runs))
    first = min(r[0][0] for r in s.values())
    last = max(r[-1][1] for r in s.values())
    late = sorted((r[0][0] - first, n) for n, r in s.items() if r[0][0] - first > 0.2)
    check(not late, f"{name}: not with the rest {what}: " + ", ".join(f"{n} +{d:.2f}s" for d, n in late))
    check(last - first <= 0.8, f"{name}: {what} took {last - first:.2f}s from first to last change")


def unison():
    """sitting down at a fire, and standing up: whatever changes, changes together, in one transition"""
    for screen in ("16:9", "deck"):
        for pad in (True, False):
            name = f"unison {screen} {'pad' if pad else 'kbm'}"
            G = Game(name, pad, screen, opts={"camp": True, "rest": True, "prompt": True, "rested": True})
            g = G.g
            g.aura("player", NEAR)
            for n, yards in (("Ana", 4), ("Bram", 7)):
                tok = g.addPlayer(n, G.L.table_from({"range": yards}))[0]
                g.aura(tok, NEAR)
            G.run(12)  # by the fire, settled
            g.TIMELINE = G.L.table()
            g.aura("player", WARM, G.L.table_from({"expirationTime": g.NOW + 600, "duration": 600}))
            G.run(6)
            together(name, g.TIMELINE, "sitting down")
            g.TIMELINE = G.L.table()
            g.unaura("player", WARM)
            g.WORLD.moving = True
            G.run(0.5)
            g.WORLD.moving = False
            G.run(8)
            together(name, g.TIMELINE, "standing up")
            # straight to the fire and down by it, the card not there yet
            g.unaura("player", NEAR)
            G.run(30)
            g.TIMELINE = G.L.table()
            g.aura("player", NEAR)
            g.aura("player", WARM, G.L.table_from({"expirationTime": g.NOW + 600, "duration": 600}))
            G.run(6)
            together(name, g.TIMELINE, "sitting straight down")
            g.TIMELINE = None
            G.clean("")


PARTS = [smoke, camp, prompt, sight, autopad, rest, screens, chatfit, unison, fuzz]


def main(only=None):
    for part in PARTS:
        if only and part.__name__ not in only:
            continue
        n = len(fails)
        part()
        print(("ok   " if len(fails) == n else "BAD  ") + "scene " + part.__name__)
    return fails


if __name__ == "__main__":
    main([a for a in sys.argv[1:] if not a.startswith("-")] or None)
    if fails:
        print(len(fails), "problems")
    sys.exit(1 if fails else 0)
