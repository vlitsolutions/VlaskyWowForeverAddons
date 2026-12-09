"""The page images: the UI state each one shows, and the captions and callouts drawn over it."""
import math
import pathlib
from dataclasses import dataclass
from typing import Callable

from PIL import Image, ImageDraw, ImageFilter, ImageFont

import render

ROOT = pathlib.Path(__file__).resolve().parents[2]
LOGO = ROOT / "public" / "logo-512.png"
W, H = 1920, 1080
UI_SCALE = 1.5
GOLD = (255, 205, 64)
UI_RIGHT = (450, 172, 1440, 860)   # the UI on the right, callouts on the left
UI_LEFT = (30, 172, 1400, 860)     # the UI on the left, callouts on the right
LEFT_W = 380
RIGHT_X, RIGHT_W = 1470, 410
INK = (236, 240, 242)
MUTED = (160, 178, 184)
PANEL = (9, 22, 27)


def heading_font(px, weight=800):
    f = ImageFont.truetype(render.SANS, px)
    try:
        f.set_variation_by_axes([100, weight])
    except Exception:
        pass
    return f


# ---------------------------------------------------------------------------
# UI renders
# ---------------------------------------------------------------------------
class UIShot:
    """A rendered piece of UI and how to find things in it."""

    def __init__(self, session, frames, pad=0, extra=None):
        self.ops = session.collect(*frames)
        l, b, w, h = session.rect(frames[0])
        if extra:
            l, b, w, h = extra(l, b, w, h)
        self.left, self.top = l - pad, b + h + pad
        canvas = render.Canvas(self.left, self.top, w + pad * 2, h + pad * 2, UI_SCALE, session.names)
        self.img = canvas.draw(self.ops)
        self.place = (0, 0, 1.0)

    def find(self, text, kind="text", nth=0, exact=False, leftmost=False):
        hits = []
        for op in self.ops:
            if op["kind"] != kind:
                continue
            value = op.get("text") if kind == "text" else op.get("tex")
            plain = render.TOKEN.sub("", str(value))
            if (plain.strip() == text) if exact else (text in plain):
                hits.append(op)
        if len(hits) <= nth:
            raise LookupError(f"not in the UI: {text!r}")
        if leftmost:
            return min(hits, key=lambda op: op["l"])
        return hits[nth]

    def column_bottom(self, header_op):
        """The lowest text drawn under a column header (its last visible row)."""
        hx0, hx1 = header_op["l"] - 40, header_op["l"] + max(header_op["w"], 40) + 40
        low = None
        for op in self.ops:
            if op["kind"] == "text" and op is not header_op and hx0 <= op["l"] <= hx1 and op["b"] < header_op["b"]:
                if low is None or op["b"] < low["b"]:
                    low = op
        return low or header_op

    def box(self, op, pad=0):
        """An op's rect in final-image pixels (x0, y0, x1, y1)."""
        dx, dy, k = self.place
        x0 = dx + k * (op["l"] - self.left) * UI_SCALE
        y0 = dy + k * (self.top - (op["b"] + op["h"])) * UI_SCALE
        x1 = x0 + k * op["w"] * UI_SCALE
        y1 = y0 + k * op["h"] * UI_SCALE
        if op["h"] < 2:
            y0 -= 9 * UI_SCALE * k
            y1 += 9 * UI_SCALE * k
        return (x0 - pad, y0 - pad, x1 + pad, y1 + pad)

    def rect_box(self, rect, pad=0):
        l, b, w, h = rect
        return self.box({"l": l, "b": b, "w": w, "h": h}, pad)

    def row_box(self, op, table_rect, pad=2):
        """The whole table row that an op sits in."""
        tx0, _, tx1, _ = self.rect_box(table_rect)
        _, y0, _, y1 = self.box(op)
        return (tx0 + 2, y0 - pad, tx1 - 16, y1 + pad)

    def text_box(self, op, pad=4):
        """Like box(), but for a text op that has no width: its measured extent."""
        x0, y0, x1, y1 = self.box(op)
        dx, dy, k = self.place
        if x1 - x0 < 2:
            width = render.measure(op.get("font"), op["text"], op.get("size") or 0) * UI_SCALE * k
            point = op.get("point") or "CENTER"
            if "RIGHT" in point:
                x0 -= width
            elif "LEFT" not in point:
                x0 -= width / 2
            x1 = x0 + width
        elif (op.get("justifyH") or "LEFT") == "LEFT":
            width = render.measure(op.get("font"), op["text"], op.get("size") or 0) * UI_SCALE * k
            x1 = min(x1, x0 + width)
        if y1 - y0 < 2:
            y0 -= 9 * k
            y1 += 9 * k
        return (x0 - pad, y0 - pad, x1 + pad, y1 + pad)


def span(*boxes):
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


# ---------------------------------------------------------------------------
# drawing the page image
# ---------------------------------------------------------------------------
def background():
    img = Image.new("RGB", (W, H))
    px = img.load()
    for y in range(H):
        for x in range(0, W, 2):
            dx, dy = (x - W * 0.5) / W, (y - H * 0.32) / H
            glow = max(0.0, 1 - math.sqrt(dx * dx * 1.6 + dy * dy * 2.4))
            r = int(7 + 18 * glow)
            g = int(18 + 40 * glow)
            b = int(23 + 46 * glow)
            px[x, y] = (r, g, b)
            if x + 1 < W:
                px[x + 1, y] = (r, g, b)
    return img.convert("RGBA")


def paste_ui(page, shot, box):
    """Fit the UI render into box (x, y, w, h) with a shadow; remember the placement."""
    x, y, w, h = box
    k = min(w / shot.img.width, h / shot.img.height, 1.0)
    ui = shot.img if k == 1.0 else shot.img.resize((int(shot.img.width * k), int(shot.img.height * k)), Image.LANCZOS)
    ox, oy = int(x + (w - ui.width) / 2), int(y + (h - ui.height) / 2)
    shadow = Image.new("RGBA", page.size, (0, 0, 0, 0))
    alpha = ui.split()[3].point(lambda v: 170 if v > 8 else 0)
    shadow.paste((0, 0, 0, 255), (ox + 10, oy + 16), alpha)
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    page.alpha_composite(shadow)
    page.alpha_composite(ui, (ox, oy))
    shot.place = (ox, oy, k)


def header(page, title, subtitle):
    d = ImageDraw.Draw(page)
    d.text((72, 48), title, font=heading_font(54, 800), fill=INK)
    d.text((74, 118), subtitle, font=heading_font(27, 450), fill=MUTED)
    logo = Image.open(LOGO).convert("RGBA").resize((92, 92), Image.LANCZOS)
    mask = Image.new("L", logo.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 91, 91], radius=20, fill=255)
    logo.putalpha(mask)
    page.alpha_composite(logo, (W - 72 - 92 - 2, 44))
    f = heading_font(22, 700)
    name = "HCraft"
    d.text((W - 72 - 92 - 18 - f.getlength(name), 62), name, font=f, fill=GOLD)
    f2 = heading_font(16, 500)
    sub = "Writs, Waylaid & Commerce Authority Broker"
    d.text((W - 72 - 92 - 18 - f2.getlength(sub), 94), sub, font=f2, fill=MUTED)


def footer(page):
    d = ImageDraw.Draw(page)
    f = heading_font(16, 500)
    text = "Illustration rendered from HCraft's interface  ·  WoW: Forever"
    d.text((W - 72 - f.getlength(text), H - 38), text, font=f, fill=(110, 130, 136))


def highlight(page, box, radius=8):
    x0, y0, x1, y1 = box
    glow = Image.new("RGBA", page.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).rounded_rectangle([x0, y0, x1, y1], radius=radius, outline=GOLD + (200,), width=8)
    page.alpha_composite(glow.filter(ImageFilter.GaussianBlur(6)))
    d = ImageDraw.Draw(page)
    d.rounded_rectangle([x0, y0, x1, y1], radius=radius, outline=GOLD, width=3)


def bubble(page, xy, lead, rest, target=None, width=430, side=None):
    """A callout at xy (top-left), optionally joined to a target box."""
    lead_f, body_f = heading_font(25, 760), heading_font(22, 460)
    lines = []
    words = rest.split()
    line = ""
    for word in words:
        trial = (line + " " + word).strip()
        if body_f.getlength(trial) > width - 44:
            lines.append(line)
            line = word
        else:
            line = trial
    if line:
        lines.append(line)
    h = 22 + 32 + len(lines) * 30 + 16
    x, y = xy
    box = (x, y, x + width, y + h)
    if target:
        tx0, ty0, tx1, ty1 = target
        # join from the bubble side nearest the target
        cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
        tcx, tcy = (tx0 + tx1) / 2, (ty0 + ty1) / 2
        if side == "left" or (side is None and tx1 < box[0]):
            start, end = (box[0], cy), (tx1 + 2, min(max(cy, ty0 + 6), ty1 - 6))
        elif side == "right" or (side is None and tx0 > box[2]):
            start, end = (box[2], cy), (tx0 - 2, min(max(cy, ty0 + 6), ty1 - 6))
        elif side == "up" or (side is None and ty1 < box[1]):
            start, end = (min(max(tcx, box[0] + 30), box[2] - 30), box[1]), (min(max(cx, tx0 + 6), tx1 - 6), ty1 + 2)
        else:
            start, end = (min(max(tcx, box[0] + 30), box[2] - 30), box[3]), (min(max(cx, tx0 + 6), tx1 - 6), ty0 - 2)
        d = ImageDraw.Draw(page)
        d.line([start, end], fill=GOLD, width=3)
        d.ellipse([end[0] - 7, end[1] - 7, end[0] + 7, end[1] + 7], fill=GOLD, outline=(60, 40, 0), width=2)
    shadow = Image.new("RGBA", page.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([box[0] + 6, box[1] + 10, box[2] + 6, box[3] + 10], radius=16, fill=(0, 0, 0, 150))
    page.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(10)))
    panel = Image.new("RGBA", page.size, (0, 0, 0, 0))
    ImageDraw.Draw(panel).rounded_rectangle(box, radius=16, fill=PANEL + (242,), outline=GOLD, width=3)
    page.alpha_composite(panel)
    d = ImageDraw.Draw(page)
    d.text((x + 22, y + 18), lead, font=lead_f, fill=GOLD)
    for i, text in enumerate(lines):
        d.text((x + 22, y + 56 + i * 30), text, font=body_f, fill=INK)
    return box


def page_with(shot, title, subtitle, ui_box=(60, 170, 1800, 870)):
    page = background()
    header(page, title, subtitle)
    paste_ui(page, shot, ui_box)
    return page


# ---------------------------------------------------------------------------
# the shots
# ---------------------------------------------------------------------------
def writs(session):
    session.lua_do('''
      local M, ns = __mock, __ns
      local herbs, fabrics
      for _, c in ipairs(ns.Data.Crates) do
        if c.short == "Apprentice Herbs" then herbs = c end
        if c.short == "Journeyman Fabrics" then fabrics = c end
      end
      __scene.Bags(264013, 264040, { 264049, 264116 }, herbs, fabrics or ns.Data.Crates[8])
      ns.UI.MainWindow:Toggle()
      ns.UI.MainWindow:Select("writs")
      M.Advance(0.2)
      __writsTable = ns.UI.Tabs[1].table
    ''')
    shot = UIShot(session, ["HCraftFrame"])
    page = page_with(shot, "Every Craftsman's Writ in one list",
                     "All 150 writs, grouped by zone, with the reputation, the coin and what's left to buy.",
                     ui_box=UI_RIGHT)
    table = session.rect("__writsTable")
    cost_op = shot.find("AH cost")
    cost = (shot.text_box(cost_op)[0] - 34, shot.text_box(cost_op)[1], shot.rect_box(table)[2] - 18,
            shot.box(shot.find("Radiant Circlet"))[3] + 2)

    def row(name):
        x0, y0, x1, y1 = shot.row_box(shot.find(name), table)
        return (x0, y0, cost[0] - 10, y1)
    done = span(row("Azure Silk Hood"), row("Herbalist's Gloves"))
    ready = row("Lesser Mana Potion")
    for box in (done, ready, cost):
        highlight(page, box)
    bubble(page, (40, done[1] - 150), "Done already?", "Each order counts once per character: the ones you've done are greyed out.", target=done, side="right", width=LEFT_W)
    bubble(page, (40, ready[3] + 40), "Ready to hand in", "The writ and the item are both in your bags: go deliver.", target=ready, side="right", width=LEFT_W)
    bubble(page, (cost[2] - 470, cost[3] + 150), "What's left to buy", "Priced from your own auction house scan. No other addon needed.", target=cost, side="up", width=470)
    footer(page)
    return page, shot.img


def crates(session):
    session.lua_do('''
      local M, ns = __mock, __ns
      ns.UI.MainWindow:Select("crates")
      M.Advance(0.2)
      __cratesTable = ns.UI.Tabs[2].table
    ''')
    shot = UIShot(session, ["HCraftFrame"])
    page = page_with(shot, "Waylaid Crates: Favor for less gold",
                     "Every crate's Merchant's Favor and coin, what you carry, and the cheapest way to fill it.",
                     ui_box=UI_RIGHT)
    table = session.rect("__cratesTable")
    sealed = shot.text_box(shot.find("Sealed, ready to hand in"), pad=5)
    highlight(page, sealed)
    favor_op = shot.find("Favor", exact=True)
    favor = (shot.text_box(favor_op)[0] - 16, shot.text_box(favor_op)[1], shot.text_box(favor_op)[2] + 92,
             shot.box(shot.find("Apprentice Textiles"))[3] + 2)
    highlight(page, favor)
    part = shot.text_box(shot.find("20 Silverleaf (16)"), pad=3)
    full = shot.text_box(shot.find("6 Bolt of Woolen Cloth (10)"), pad=3)
    part = (part[0] - 24, part[1], part[2], part[3])
    full = (full[0] - 24, full[1], full[2], full[3])
    highlight(page, part)
    highlight(page, full)
    bubble(page, (40, sealed[1] - 40), "Ready to hand in", "Sealed crates in your bags, and the Favor they bring.", target=sealed, side="right", width=LEFT_W)
    bubble(page, (40, favor[1] + 120), "Favor and coin", "For every crate, so you fill the ones worth it.", target=favor, side="right", width=LEFT_W)
    bubble(page, (full[0] + 40, full[3] + 140), "Fill what you have", "A bundle turns yellow when you have part of it and green when you have it all.", target=full, side="up", width=500)
    footer(page)
    return page, shot.img


def recipes(session):
    session.lua_do('''
      local M, ns = __mock, __ns
      ns.UI.MainWindow:Select("recipes")
      for _, tab in ipairs(ns.UI.Tabs) do
        if tab.id == "recipes" then
          tab.expanded[ns.RecipeInfo.Key("Tailoring", "Silky Boots")] = true
          tab:Refresh()
          __recipesTable = tab.table
        end
      end
      M.Advance(0.2)
    ''')
    shot = UIShot(session, ["HCraftFrame"])
    page = page_with(shot, "Every Merchant's Favor recipe, no vendor trip",
                     "What each recipe makes, the standing it needs, and its reagents at auction house prices.",
                     ui_box=UI_RIGHT)
    table = session.rect("__recipesTable")
    creates_op = shot.find("Creates", exact=True)
    creates = (shot.text_box(creates_op)[0] - 30, shot.text_box(creates_op)[1], shot.text_box(creates_op)[0] + 230,
               shot.box(shot.find("Shining Boots", nth=1))[3] + 2)
    highlight(page, creates)
    first = shot.find("Bolt of Woolen Cloth")
    last = shot.find("Sold by")
    accordion = (shot.rect_box(table)[0] + 2, shot.box(first)[1] - 2, shot.rect_box(table)[2] - 16, shot.box(last)[3] + 2)
    highlight(page, accordion)
    find = shot.box(shot.find("Find made items"), pad=4)
    highlight(page, find)
    bubble(page, (40, creates[1] - 10), "What it makes", "Hover a recipe for its tooltip, and Creates for the item's.", target=creates, side="right", width=LEFT_W)
    bubble(page, (40, accordion[1] + 40), "Click to open", "Reagents, what you have, and what one craft costs on the AH.", target=accordion, side="right", width=LEFT_W)
    bubble(page, (find[2] - 470, accordion[3] + 24), "Find made items", "Looks up the item every recipe makes, so the AH can price it too.", target=find, side="up", width=460)
    footer(page)
    return page, shot.img


def ah_shot(session):
    return UIShot(session, ["AuctionHouseFrame"], pad=30, extra=lambda l, b, w, h: (l, b - 30, w + 130, h + 30))


def ah(session):
    session.lua_do('''
      local M, ns = __mock, __ns
      ns.UI.MainWindow:Toggle()
      M.FireEvent("AUCTION_HOUSE_SHOW")
      __scene.ahf:Show()
      M.Advance(0.2)
      M.Click(_G.HCraftAHTab1)
      M.Advance(0.5)
      __ahTable = ns.UI.AuctionTabs.defs[1].table
    ''')
    shot = ah_shot(session)
    page = page_with(shot, "Rep per gold, right in the auction house",
                     "Two extra tabs on the side of the AH. One full scan prices every writ at once.",
                     ui_box=UI_LEFT)
    table = session.rect("__ahTable")
    tabs = span(shot.box(shot.find("Craftsman", exact=True)), shot.box(shot.find("Waylaid", exact=True)))
    tabs = (tabs[0] - 46, tabs[1] - 8, tabs[2] + 12, tabs[3] + 8)
    highlight(page, tabs)
    rpg_op = shot.find("Rep/g", exact=False)
    rpg = (shot.text_box(rpg_op)[0] - 8, shot.text_box(rpg_op)[1], shot.text_box(rpg_op)[2] + 6,
           shot.box(shot.column_bottom(rpg_op))[3] + 2)
    highlight(page, rpg)
    scan = shot.box(shot.find("Full scan", leftmost=True), pad=4)
    highlight(page, scan)
    bubble(page, (RIGHT_X, tabs[1] - 30), "Its own tabs", "On the side of the AH, clear of Blizzard's tabs and Auctionator's.", target=tabs, side="left", width=RIGHT_W)
    bubble(page, (RIGHT_X, rpg[1] + 250), "Best value first", "Reputation per gold for every writ, counting what you already carry.", target=rpg, side="left", width=RIGHT_W)
    bubble(page, (scan[0] + 40, scan[3] + 300), "One scan prices it all", "Refresh shown re-checks the rows on screen before you buy.", target=scan, side="up", width=470)
    footer(page)
    return page, shot.img


def buy(session):
    session.lua_do('''
      local M, ns = __mock, __ns
      local writ = ns.Writs:Get(264031) -- Moonsight Rifle: the writ and the item to buy
      local item = ns.Items:GetID(writ.name)
      -- item rows as the AH sends them: { price each, how many one-item auctions at that price }
      M.searchResults[writ.itemID] = { commodity = false, list = { { 1480, 1 }, { 1495, 6 }, { 2150, 1 } } }
      M.searchResults[item] = { commodity = false, list = { { 1890, 1 }, { 2400, 1 } } }
      ns.UI.AuctionTabs.BuyDialog:Open("writ", writ)
      M.Advance(8)
    ''')
    shot = UIShot(session, ["AuctionHouseFrame", "HCraftBuyDialog"], pad=30,
                  extra=lambda l, b, w, h: (l, b - 30, w + 130, h + 30))
    page = page_with(shot, "Buys only what's missing",
                     "Every part is searched again first. Then one click buys it, at the price on the button.",
                     ui_box=UI_LEFT)
    dlg = session.rect("HCraftBuyDialog")
    dlg_box = shot.box({"l": dlg[0], "b": dlg[1], "w": dlg[2], "h": dlg[3]}, pad=6)
    ImageDraw.Draw(page)  # the dialog itself stands out: no frame around it
    writ_row = shot.text_box(shot.find("Craftsman's Writ: Moonsight Rifle"), pad=4)
    buy_writ = shot.box(shot.find("Buy Writ:"))
    buy_item = shot.box(shot.find("Buy Item:"))
    buttons = (dlg_box[0] + 14, min(buy_writ[1], buy_item[1]) - 6, max(buy_writ[2], buy_item[2]) + 6, max(buy_writ[3], buy_item[3]) + 6)
    writ_line = (dlg_box[0] + 14, writ_row[1] - 2, dlg_box[2] - 26, writ_row[3] + 2)
    highlight(page, writ_line)
    highlight(page, buttons)
    bubble(page, (RIGHT_X, writ_line[1] - 60), "Searched just now", "Each part's price comes from a fresh auction house search.", target=writ_line, side="left", width=RIGHT_W)
    bubble(page, (RIGHT_X, buttons[1] + 60), "One click, at that price", "Buy Writ and Buy Item buy at once, one click per purchase as WoW requires. It never pays more than the button shows.", target=buttons, side="left", width=RIGHT_W)
    footer(page)
    return page, shot.img


def tooltip_image(rich, scale=1.5, min_width=0):
    """A WoW-style tooltip from GameTooltip.rich lines."""
    title_f = render.font("sans-bold", 14 * scale)
    body_f = render.font("sans", 12 * scale)
    rows = []
    for i, line in enumerate(rich):
        f = title_f if i == 0 else body_f
        lc = tuple(int(c * 255) for c in line["lc"]) if line.get("lc") else (render.WHITE if i == 0 else (255, 210, 0) if False else render.WHITE)
        left = render.parse(line["left"], lc)
        right = render.parse(line["right"], tuple(int(c * 255) for c in line["rc"]) if line.get("rc") else render.WHITE) if line.get("right") else []
        rows.append((f, left, right))

    def width(f, runs):
        total = 0
        for r in runs:
            total += f.getlength(r[1]) if r[0] == "text" else render.icon_size(r[1], 12)[0] * scale
        return total

    inner = max([width(f, l) + (width(f, r) + 30 * scale if r else 0) for f, l, r in rows] + [min_width])
    line_h = 17 * scale
    w = int(inner + 20 * scale)
    h = int(len(rows) * line_h + 18 * scale)
    img = Image.new("RGBA", (w + 4, h + 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([1, 1, w, h], radius=int(5 * scale), fill=(6, 8, 20, 238), outline=(140, 140, 150), width=max(1, int(scale)))
    y = 9 * scale + line_h * 0.75
    for f, left, right in rows:
        def draw(runs, x0):
            x = x0
            for r in runs:
                if r[0] == "text":
                    d.text((x + scale, y + scale), r[1], font=f, fill=(0, 0, 0, 200), anchor="ls")
                    d.text((x, y), r[1], font=f, fill=r[2], anchor="ls")
                    x += f.getlength(r[1])
                else:
                    iw, ih, ix, iy = render.icon_size(r[1], 12)
                    render.draw_texture(img, x + ix * scale, y - ih * scale * 0.85, iw * scale, ih * scale, r[1].split(":")[0], {})
                    x += (iw + ix) * scale
        draw(left, 10 * scale)
        if right:
            draw(right, w - 10 * scale - width(f, right))
        y += line_h
    return img


def minimap(session):
    session.lua_do('''
      local M, ns = __mock, __ns
      if _G.HCraftBuyDialog then _G.HCraftBuyDialog:Hide() end
      M.FireEvent("AUCTION_HOUSE_CLOSED")
      __scene.ahf:Hide()
      M.Advance(0.5)
      GameTooltip:SetOwner(UIParent)
      ns.UI.MinimapButton:FillTooltip(GameTooltip)
      __scene.mmTip = GameTooltip.rich
      M.HoverItem(264031) -- Moonsight Rifle: the writ and its item still to buy
      __scene.writTip = GameTooltip.rich
    ''')
    from make_screens import py
    scene = session.lua.globals()["__scene"]
    mm_rich, writ_rich = py(scene["mmTip"]), py(scene["writTip"])
    mm_tip = tooltip_image(mm_rich, scale=1.45)
    writ_tip = tooltip_image(writ_rich, scale=1.6)
    page = background()
    header(page, "Hover for the essentials",
           "The crate button sums up your day. Every writ's tooltip shows the cost to finish and rep per gold.")
    # the minimap: a plain map disc, with the button where the addon puts it
    mm = session.rect("Minimap")
    btn = session.rect("HCraftMinimapButton")
    k = 2.2
    cx, cy, r = 280, 420, int(mm[2] / 2 * k)
    disc = Image.new("RGBA", page.size, (0, 0, 0, 0))
    dd = ImageDraw.Draw(disc)
    dd.ellipse([cx - r - 10, cy - r - 10, cx + r + 10, cy + r + 10], fill=(70, 58, 38))
    dd.ellipse([cx - r - 4, cy - r - 4, cx + r + 4, cy + r + 4], fill=(150, 124, 70))
    dd.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(46, 70, 44))
    for i in range(9):
        rr = r * (0.2 + i * 0.09)
        dd.ellipse([cx - rr * 1.1, cy - rr * 0.8, cx + rr * 0.9, cy + rr], outline=(58, 86, 54), width=3)
    dd.polygon([(cx, cy - 18), (cx + 12, cy + 14), (cx, cy + 6), (cx - 12, cy + 14)], fill=(250, 250, 250))
    page.alpha_composite(disc)
    # the button, drawn from the addon's own frame, bigger than life
    bk = 4.0
    ops = session.collect("HCraftMinimapButton")
    canvas = render.Canvas(btn[0] - 4, btn[1] + btn[3] + 4, btn[2] + 8, btn[3] + 8, bk, session.names)
    btn_img = canvas.draw(ops)
    mmcx, mmcy = mm[0] + mm[2] / 2, mm[1] + mm[3] / 2
    bcx, bcy = btn[0] + btn[2] / 2, btn[1] + btn[3] / 2
    px, py_ = cx + (bcx - mmcx) * k, cy - (bcy - mmcy) * k
    br = 16 * bk
    ring = Image.new("RGBA", page.size, (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    rd.ellipse([px - br, py_ - br, px + br, py_ + br], fill=(20, 18, 14), outline=(200, 170, 90), width=6)
    page.alpha_composite(ring)
    page.alpha_composite(btn_img, (int(px - btn_img.width / 2 + 2 * bk), int(py_ - btn_img.height / 2 + 2 * bk)))
    btn_box = (px - br - 8, py_ - br - 8, px + br + 8, py_ + br + 8)
    highlight(page, btn_box, radius=int(br))
    # the button's tooltip beside the map, the writ's on the right
    mx, my = 560, 196
    page.alpha_composite(mm_tip, (mx, my))
    wx, wy = W - 72 - writ_tip.width, 196
    page.alpha_composite(writ_tip, (wx, wy))
    line_h = 17 * 1.6
    rows = [render.TOKEN.sub("", line["left"]) for line in writ_rich]
    first = next((i for i, t in enumerate(rows) if t.startswith("Cost to finish")), 4)
    last = next((i for i, t in enumerate(rows) if "per gold" in t.lower() or "rep/g" in t.lower()), len(rows) - 1)
    cost = (wx - 4, wy + 9 * 1.6 + line_h * first - 4, wx + writ_tip.width + 2, wy + 9 * 1.6 + line_h * (last + 1) + 6)
    highlight(page, cost)
    bubble(page, (70, py_ + br + 60), "The crate button", "Left-click opens HCraft, right-click the crates. Drag it around the minimap.", target=btn_box, side="up", width=440)
    bubble(page, (mx, my + mm_tip.height + 40), "Your progress at a glance", "Standing, Favor, rep today, writs done and ready, and the supply quests.", target=(mx, my, mx + mm_tip.width, my + mm_tip.height), side="up", width=mm_tip.width)
    bubble(page, (wx, wy + writ_tip.height + 40), "Every writ's tooltip", "The reward, who takes it, the cost to finish with each part, and rep per gold.", target=cost, side="up", width=writ_tip.width)
    footer(page)
    return page, None


@dataclass
class Shot:
    name: str
    make_fn: Callable

    def make(self, session):
        return self.make_fn(session)


SHOTS = [
    Shot("1-writs", writs),
    Shot("2-crates", crates),
    Shot("3-recipes", recipes),
    Shot("4-auction-house", ah),
    Shot("5-buy", buy),
    Shot("6-tooltips", minimap),
]
