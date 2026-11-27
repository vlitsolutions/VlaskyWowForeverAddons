"""Draw the collected UI operations with PIL, in a WoW-like style.

Text uses free fonts standing in for the client's (Open Sans for Friz Quadrata, Liberation Sans
Narrow for Arial Narrow). Icons are simple drawn shapes: no game art is used.
"""
import math
import re
from functools import lru_cache

from PIL import Image, ImageDraw, ImageFont

SANS = "/usr/share/fonts/truetype/google-fonts/ofl/opensans/OpenSans[wdth,wght].ttf"
NARROW = "/usr/share/fonts/truetype/liberation/LiberationSansNarrow-Regular.ttf"
NARROW_BOLD = "/usr/share/fonts/truetype/liberation/LiberationSansNarrow-Bold.ttf"

GOLD = (255, 209, 0)
WHITE = (255, 255, 255)
GREY = (128, 128, 128)

# font object -> (family, size, colour)
FONT_OBJECTS = {
    "GameFontNormal": ("sans", 12, GOLD),
    "GameFontNormalSmall": ("sans", 10, GOLD),
    "GameFontNormalLarge": ("sans-bold", 16, GOLD),
    "GameFontNormalHuge": ("sans-bold", 20, GOLD),
    "GameFontHighlight": ("sans", 12, WHITE),
    "GameFontHighlightSmall": ("sans", 10, WHITE),
    "GameFontHighlightLarge": ("sans-bold", 16, WHITE),
    "GameFontDisable": ("sans", 12, GREY),
    "GameFontDisableSmall": ("sans", 10, GREY),
    "GameFontRedSmall": ("sans", 10, (255, 26, 26)),
    "GameFontGreenSmall": ("sans", 10, (26, 255, 26)),
    "GameTooltipText": ("sans", 12, WHITE),
    "GameTooltipHeaderText": ("sans-bold", 14, WHITE),
    "Number12Font": ("narrow", 12, WHITE),
    "NumberFontNormal": ("narrow-bold", 12, WHITE),
}


@lru_cache(maxsize=None)
def font(family, px):
    px = max(4, int(round(px)))
    if family.startswith("sans"):
        f = ImageFont.truetype(SANS, px)
        try:
            f.set_variation_by_axes([96, 680 if family == "sans-bold" else 560])
        except Exception:
            pass
        return f
    return ImageFont.truetype(NARROW_BOLD if family == "narrow-bold" else NARROW, px)


def font_spec(name, size=None):
    family, pt, color = FONT_OBJECTS.get(name or "", ("sans", 10, WHITE))
    if size:
        pt = size
    return family, pt, color


# ---------------------------------------------------------------------------
# WoW text escapes: |cffRRGGBB ... |r colours, |Tpath:h:w:x:y|t textures
# ---------------------------------------------------------------------------
TOKEN = re.compile(r"\|c([0-9a-fA-F]{8})|\|r|\|T([^|]*)\|t|\|n|\|\|")


def parse(text, base_color):
    """-> list of ("text", str, colour) / ("icon", spec)"""
    runs, color, pos = [], base_color, 0
    for m in TOKEN.finditer(text):
        if m.start() > pos:
            runs.append(("text", text[pos:m.start()], color))
        tok = m.group(0)
        if m.group(1):
            hexv = m.group(1)
            color = (int(hexv[2:4], 16), int(hexv[4:6], 16), int(hexv[6:8], 16))
        elif tok == "|r":
            color = base_color
        elif m.group(2) is not None:
            runs.append(("icon", m.group(2)))
        elif tok == "||":
            runs.append(("text", "|", color))
        pos = m.end()
    if pos < len(text):
        runs.append(("text", text[pos:], color))
    return runs


def icon_size(spec, pt):
    parts = spec.split(":")
    h = float(parts[1]) if len(parts) > 1 and parts[1] not in ("", "0") else pt
    w = float(parts[2]) if len(parts) > 2 and parts[2] not in ("", "0") else h
    x = float(parts[3]) if len(parts) > 3 and parts[3] else 0
    y = float(parts[4]) if len(parts) > 4 and parts[4] else 0
    return w, h, x, y


def measure(name, text, size=0):
    """Text width in UI units, as the renderer will draw it (called from Lua)."""
    family, pt, _ = font_spec(name, size or None)
    f = font(family, pt * 4)
    width = 0.0
    for run in parse(str(text), WHITE):
        if run[0] == "text":
            width += f.getlength(run[1]) / 4
        else:
            w, _, x, _ = icon_size(run[1], pt)
            width += w + x
    return width


# ---------------------------------------------------------------------------
# drawn icons
# ---------------------------------------------------------------------------
ICON_BASE = 50_000_000
COIN = {"Gold": ((255, 222, 90), (176, 128, 20)), "Silver": ((235, 238, 242), (128, 134, 142)),
        "Copper": ((236, 146, 84), (140, 72, 30))}


def _box(d, x, y, w, h, fill, edge, r=None):
    r = max(1, int(min(w, h) * 0.18)) if r is None else r
    d.rounded_rectangle([x, y, x + w - 1, y + h - 1], radius=r, fill=fill, outline=edge, width=max(1, int(w / 14)))


def item_kind(name):
    n = (name or "").lower()
    if n.startswith("craftsman's writ") or n.startswith("sealed") and "writ" in n:
        return "writ"
    if "crate" in n:
        return "crate"
    for p in ("pattern:", "recipe:", "plans:", "schematic:", "formula:"):
        if n.startswith(p):
            return "recipe"
    if any(k in n for k in ("potion", "elixir", "flask", "oil", "vial", "draught")):
        return "potion"
    if any(k in n for k in ("cloth", "silk", "linen", "wool", "mageweave", "runecloth", "bolt", "thread", "felcloth")):
        return "cloth"
    if any(k in n for k in ("ore", " bar", "bar", "stone", "ingot", "widget", "tube", "transformer", "bolts", "powder")):
        return "metal"
    if any(k in n for k in ("leather", "hide", "scale", "skin")):
        return "leather"
    if any(k in n for k in ("leaf", "bloom", "weed", "root", "moss", "lily", "lotus", "thistle", "blood", "royal",
                            "thorn", "grave", "sungrass", "fadeleaf", "wildvine", "dreamfoil", "khadgar", "gromsblood",
                            "firebloom", "purple", "arthas", "sansam", "cap", "mushroom", "herb")):
        return "herb"
    if any(k in n for k in ("dye", "salt", "spice", "egg", "meat", "fish", "flour")):
        return "trade"
    return "gear"


ITEM_COLORS = {
    "writ": ((235, 218, 170), (120, 92, 46)), "crate": ((178, 120, 62), (82, 50, 20)),
    "recipe": ((226, 206, 160), (118, 40, 40)), "potion": ((90, 140, 220), (40, 60, 120)),
    "cloth": ((214, 200, 170), (110, 96, 70)), "metal": ((168, 176, 186), (80, 86, 96)),
    "leather": ((150, 100, 60), (70, 44, 20)), "herb": ((110, 170, 80), (40, 80, 30)),
    "trade": ((200, 90, 70), (100, 40, 30)), "gear": ((120, 150, 180), (50, 64, 80)),
}


def draw_item_icon(img, x, y, w, h, kind):
    d = ImageDraw.Draw(img)
    light, dark = ITEM_COLORS.get(kind, ITEM_COLORS["gear"])
    _box(d, x, y, w, h, (28, 24, 20), (70, 62, 50), r=max(1, int(w * 0.12)))
    cx, cy, s = x + w / 2, y + h / 2, w * 0.36
    if kind in ("writ", "recipe"):
        d.rounded_rectangle([cx - s * 1.1, cy - s * 0.55, cx + s * 1.1, cy + s * 0.55], radius=s * 0.3, fill=light, outline=dark)
        d.ellipse([cx - s * 0.32, cy + s * 0.05, cx + s * 0.32, cy + s * 0.69], fill=(178, 32, 40) if kind == "writ" else (60, 90, 170))
    elif kind == "crate":
        d.rectangle([cx - s, cy - s * 0.85, cx + s, cy + s * 0.85], fill=light, outline=dark, width=max(1, int(w / 12)))
        d.line([cx - s, cy - s * 0.85, cx + s, cy + s * 0.85], fill=dark, width=max(1, int(w / 12)))
    elif kind == "potion":
        d.ellipse([cx - s * 0.85, cy - s * 0.3, cx + s * 0.85, cy + s * 1.0], fill=light, outline=dark)
        d.rectangle([cx - s * 0.25, cy - s * 0.95, cx + s * 0.25, cy - s * 0.2], fill=(200, 200, 210))
    elif kind == "herb":
        d.ellipse([cx - s * 0.9, cy - s * 0.9, cx + s * 0.2, cy + s * 0.5], fill=light, outline=dark)
        d.ellipse([cx - s * 0.1, cy - s * 0.5, cx + s * 0.9, cy + s * 0.9], fill=light, outline=dark)
    elif kind == "metal":
        d.polygon([(cx - s, cy + s * 0.4), (cx - s * 0.5, cy - s * 0.4), (cx + s, cy - s * 0.4), (cx + s * 0.5, cy + s * 0.4)], fill=light, outline=dark)
    elif kind == "cloth":
        d.rounded_rectangle([cx - s, cy - s * 0.7, cx + s, cy + s * 0.7], radius=s * 0.4, fill=light, outline=dark)
        d.line([cx - s * 0.6, cy - s * 0.7, cx - s * 0.6, cy + s * 0.7], fill=dark, width=max(1, int(w / 14)))
    elif kind == "leather":
        d.polygon([(cx - s, cy - s * 0.6), (cx + s * 0.8, cy - s * 0.8), (cx + s, cy + s * 0.6), (cx - s * 0.7, cy + s * 0.8)], fill=light, outline=dark)
    elif kind == "trade":
        d.ellipse([cx - s * 0.8, cy - s * 0.8, cx + s * 0.8, cy + s * 0.8], fill=light, outline=dark)
    else:
        d.polygon([(cx, cy - s), (cx + s * 0.9, cy - s * 0.4), (cx + s * 0.7, cy + s * 0.8), (cx, cy + s), (cx - s * 0.7, cy + s * 0.8), (cx - s * 0.9, cy - s * 0.4)], fill=light, outline=dark)


def draw_coin(img, x, y, w, h, metal):
    d = ImageDraw.Draw(img)
    face, edge = COIN[metal]
    s = min(w, h)
    ox, oy = x + (w - s) / 2, y + (h - s) / 2
    d.ellipse([ox, oy, ox + s - 1, oy + s - 1], fill=edge)
    inset = max(1, s * 0.12)
    d.ellipse([ox + inset, oy + inset, ox + s - 1 - inset, oy + s - 1 - inset], fill=face)
    hi = tuple(min(255, c + 40) for c in face)
    d.ellipse([ox + s * 0.28, oy + s * 0.22, ox + s * 0.5, oy + s * 0.44], fill=hi)


def draw_favor(img, x, y, w, h):
    d = ImageDraw.Draw(img)
    s = min(w, h)
    ox, oy = x + (w - s) / 2, y + (h - s) / 2
    d.ellipse([ox, oy, ox + s - 1, oy + s - 1], fill=(40, 70, 90), outline=(220, 180, 80), width=max(1, int(s / 8)))
    cx, cy, r = ox + s / 2, oy + s / 2, s * 0.28
    d.polygon([(cx, cy - r), (cx + r * 0.8, cy), (cx, cy + r), (cx - r * 0.8, cy)], fill=(120, 220, 200))


def draw_glyph(img, x, y, w, h, tex, vertex=None, rotation=None):
    d = ImageDraw.Draw(img)
    t = tex.lower().replace("\\\\", "\\")
    s = min(w, h)
    cx, cy = x + w / 2, y + h / 2
    lw = max(1, int(s / 7))
    if "readycheck-ready" in t:
        d.line([(cx - s * 0.32, cy), (cx - s * 0.08, cy + s * 0.26), (cx + s * 0.36, cy - s * 0.3)], fill=(60, 220, 60), width=lw + 1, joint="curve")
    elif "readycheck-notready" in t:
        d.line([(cx - s * 0.3, cy - s * 0.3), (cx + s * 0.3, cy + s * 0.3)], fill=(230, 50, 50), width=lw + 1)
        d.line([(cx - s * 0.3, cy + s * 0.3), (cx + s * 0.3, cy - s * 0.3)], fill=(230, 50, 50), width=lw + 1)
    elif "readycheck-waiting" in t:
        col = (255, 200, 60)
        d.polygon([(cx - s * 0.3, cy - s * 0.38), (cx + s * 0.3, cy - s * 0.38), (cx, cy)], outline=col, fill=(90, 70, 20))
        d.polygon([(cx - s * 0.3, cy + s * 0.38), (cx + s * 0.3, cy + s * 0.38), (cx, cy)], outline=col, fill=col)
    elif "lockicon" in t:
        d.rounded_rectangle([cx - s * 0.3, cy - s * 0.05, cx + s * 0.3, cy + s * 0.38], radius=s * 0.06, fill=(210, 170, 60), outline=(90, 70, 20))
        d.arc([cx - s * 0.22, cy - s * 0.4, cx + s * 0.22, cy + s * 0.1], 180, 360, fill=(200, 200, 205), width=lw)
    elif "plusbutton" in t or "minusbutton" in t:
        _box(d, x + s * 0.1, y + s * 0.1, s * 0.8, s * 0.8, (40, 40, 44), (150, 150, 160), r=max(1, int(s * 0.12)))
        d.line([(cx - s * 0.22, cy), (cx + s * 0.22, cy)], fill=(230, 230, 230), width=lw)
        if "plus" in t:
            d.line([(cx, cy - s * 0.22), (cx, cy + s * 0.22)], fill=(230, 230, 230), width=lw)
    elif "expandarrow" in t:
        d.polygon([(cx - s * 0.28, cy - s * 0.14), (cx + s * 0.28, cy - s * 0.14), (cx, cy + s * 0.2)], fill=GOLD)
    elif "arrow-up" in t:
        d.polygon([(cx - s * 0.3, cy + s * 0.15), (cx + s * 0.3, cy + s * 0.15), (cx, cy - s * 0.2)], fill=GOLD)
    elif "arrow-down" in t:
        d.polygon([(cx - s * 0.3, cy - s * 0.15), (cx + s * 0.3, cy - s * 0.15), (cx, cy + s * 0.2)], fill=GOLD)
    elif "sizegrabber" in t:
        for k in (0.3, 0.6, 0.9):
            d.line([(x + w * k, y + h), (x + w, y + h * k)], fill=(150, 150, 150), width=1)
    elif "moneyframe" in t:
        metal = "Gold" if "gold" in t else ("Silver" if "silver" in t else "Copper")
        draw_coin(img, x, y, w, h, metal)
    elif "inv_crate" in t:
        draw_item_icon(img, x, y, w, h, "crate")
    elif "inv_scroll" in t:
        draw_item_icon(img, x, y, w, h, "writ")
    elif "coin" in t or t == "1":
        draw_favor(img, x, y, w, h)
    elif "white8x8" in t:
        col = tuple(int(c * 255) for c in (vertex or (1, 1, 1, 1))[:3])
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=col)
    elif "trackingborder" in t or "minimap-background" in t or "highlight" in t:
        pass  # drawn by the minimap shot itself
    else:
        return False
    return True


def draw_texture(img, x, y, w, h, tex, names, vertex=None, rotation=None):
    """tex: a path or a file ID; names: item ID -> name, for item icons"""
    try:
        fid = int(float(tex))
    except ValueError:
        fid = None
    if fid is not None and fid >= ICON_BASE:
        item = fid - ICON_BASE
        draw_item_icon(img, x, y, w, h, item_kind(names.get(item, "")))
        return
    if fid is not None and fid in (134400, 134939):
        draw_item_icon(img, x, y, w, h, "recipe" if fid == 134939 else "gear")
        return
    if fid == 1:
        draw_favor(img, x, y, w, h)
        return
    draw_glyph(img, x, y, w, h, str(tex), vertex, rotation)


# ---------------------------------------------------------------------------
# operations -> image
# ---------------------------------------------------------------------------
class Canvas:
    def __init__(self, left, top, width, height, scale, names, bg=(0, 0, 0, 0)):
        self.left, self.top, self.scale = left, top, scale
        self.img = Image.new("RGBA", (int(width * scale), int(height * scale)), bg)
        self.names = names

    def box(self, l, b, w, h):
        s = self.scale
        return (l - self.left) * s, (self.top - (b + h)) * s, w * s, h * s

    def _composite(self, layer, ox, oy, alpha=1, desat=False):
        """Blend a small layer onto the image at (ox, oy), clipped to the image."""
        if desat:
            r, g, b, a = layer.split()
            grey = Image.merge("RGB", (r, g, b)).convert("L")
            layer = Image.merge("RGBA", (grey, grey, grey, a))
        if alpha < 1:
            layer.putalpha(layer.split()[3].point(lambda v: int(v * alpha)))
        W, H = self.img.size
        sx, sy = max(0, -ox), max(0, -oy)
        dx, dy = max(0, ox), max(0, oy)
        w = min(layer.width - sx, W - dx)
        h = min(layer.height - sy, H - dy)
        if w <= 0 or h <= 0:
            return
        self.img.alpha_composite(layer, dest=(dx, dy), source=(sx, sy, sx + w, sy + h))

    def _new(self, x, y, w, h, pad=2):
        ox, oy = int(math.floor(x)) - pad, int(math.floor(y)) - pad
        layer = Image.new("RGBA", (int(math.ceil(w)) + pad * 2 + 2, int(math.ceil(h)) + pad * 2 + 2), (0, 0, 0, 0))
        return layer, ox, oy

    def rect(self, op):
        x, y, w, h = self.box(op["l"], op["b"], op["w"], op["h"])
        if w <= 0 or h <= 0:
            return
        r, g, b, a = (list(op["color"]) + [1])[:4]
        a *= op.get("alpha", 1)
        layer, ox, oy = self._new(x, y, w, h, 0)
        ImageDraw.Draw(layer).rectangle([x - ox, y - oy, x - ox + max(1, w) - 1, y - oy + max(1, h) - 1],
                                        fill=(int(r * 255), int(g * 255), int(b * 255), int(a * 255)))
        self._composite(layer, ox, oy)

    def tex(self, op):
        x, y, w, h = self.box(op["l"], op["b"], op["w"], op["h"])
        if w <= 0 or h <= 0:
            return
        layer, ox, oy = self._new(x, y, w, h)
        draw_texture(layer, x - ox, y - oy, w, h, op["tex"], self.names, op.get("vertex"), op.get("rotation"))
        self._composite(layer, ox, oy, op.get("alpha", 1), op.get("desat"))

    def check(self, op):
        x, y, w, h = self.box(op["l"], op["b"], op["w"], op["h"])
        layer, ox, oy = self._new(x, y, w, h)
        d = ImageDraw.Draw(layer)
        s = min(w, h) * 0.78
        bx, by = x - ox + (w - s) / 2, y - oy + (h - s) / 2
        _box(d, bx, by, s, s, (20, 20, 22), (150, 140, 110), r=max(1, int(s * 0.15)))
        if op.get("checked"):
            lw = max(2, int(s / 6))
            d.line([(bx + s * 0.2, by + s * 0.52), (bx + s * 0.42, by + s * 0.74), (bx + s * 0.82, by + s * 0.24)],
                   fill=GOLD, width=lw, joint="curve")
        self._composite(layer, ox, oy, op.get("alpha", 1))

    def text(self, op):
        family, pt, base = font_spec(op.get("font"), op.get("size"))
        color = op.get("color")
        if color:
            base = tuple(int(c * 255) for c in list(color)[:3])
        s = self.scale
        f = font(family, pt * s)
        runs = parse(str(op["text"]), base)

        def run_width(run):
            if run[0] == "text":
                return f.getlength(run[1])
            iw, _, ix, _ = icon_size(run[1], pt)
            return (iw + ix) * s

        widths = [run_width(r) for r in runs]
        total = sum(widths)
        x, y, w, h = self.box(op["l"], op["b"], op["w"], op["h"])
        point = op.get("point") or "CENTER"
        justify = op.get("justifyH") or "CENTER"
        if w > 2 and total > w + 1:  # truncated with "...", as the client does
            budget = w - f.getlength("...")
            out, used = [], 0
            for run, rw in zip(runs, widths):
                if used + rw <= budget:
                    out.append(run)
                    used += rw
                    continue
                if run[0] == "text":
                    txt = run[1]
                    while txt and used + f.getlength(txt) > budget:
                        txt = txt[:-1]
                    if txt:
                        out.append(("text", txt, run[2]))
                        used += f.getlength(txt)
                last = next((r[2] for r in reversed(out) if r[0] == "text"), base)
                out.append(("text", "...", last))
                break
            runs = out
            widths = [run_width(r) for r in runs]
            total = sum(widths)
        if w > 2:
            x0 = x if justify == "LEFT" else (x + w - total if justify == "RIGHT" else x + (w - total) / 2)
        else:
            x0 = x if "LEFT" in point else (x - total if "RIGHT" in point else x - total / 2)
        ascent, descent = f.getmetrics()
        line_h = pt * s
        if h > 2:
            cy = y + h / 2
        elif point.startswith("TOP"):
            cy = y + line_h / 2
        elif point.startswith("BOTTOM"):
            cy = y - line_h / 2
        else:
            cy = y
        baseline = cy + (ascent - descent) / 2 - descent * 0.1
        icon_h = max([icon_size(r[1], pt)[1] * s for r in runs if r[0] == "icon"] + [line_h])
        pad = int(4 * s) + 2
        layer, ox, oy = self._new(x0, cy - max(icon_h, ascent + descent) / 2 - pad, total, max(icon_h, ascent + descent) + pad * 2, pad)
        d = ImageDraw.Draw(layer)
        outline = "OUTLINE" in str(op.get("flags") or "")
        cx = x0
        for run, rw in zip(runs, widths):
            if run[0] == "text" and run[1]:
                px, py = cx - ox, baseline - oy
                if outline:
                    d.text((px, py), run[1], font=f, fill=run[2], anchor="ls", stroke_width=max(1, int(s * 1.3)), stroke_fill=(0, 0, 0))
                else:
                    d.text((px + s, py + s), run[1], font=f, fill=(0, 0, 0, 200), anchor="ls")
                    d.text((px, py), run[1], font=f, fill=run[2], anchor="ls")
            elif run[0] == "icon":
                iw, ih, ix, iy = icon_size(run[1], pt)
                spec = run[1].split(":")[0]
                draw_texture(layer, cx - ox + ix * s, cy - oy - ih * s / 2 - iy * s, iw * s, ih * s, spec, self.names)
            cx += rw
        self._composite(layer, ox, oy, op.get("alpha", 1))

    def draw(self, ops):
        for op in ops:
            getattr(self, op["kind"])(op)
        return self.img
