#!/usr/bin/env python3
"""Page screenshots for HClerk (VlaskyCommerce), rendered from the addon's own UI code.

    pip install lupa pillow
    python3 tools/screens/make_screens.py            # writes public/screenshots/*.png
    python3 tools/screens/make_screens.py --raw      # also the bare UI renders, in tools/out/screens/

The addon runs in the offline WoW mock (tools/test/wow_mock.lua) with a made-up play session
(scene.lua). Every visible frame, texture and text is collected (collect.lua) and drawn in a
WoW-like style (render.py), then captions and callouts are added (compose.py). These are
renders, not in-game captures: real screenshots should replace them when there are some.
"""
import argparse
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import compose  # noqa: E402
import loader  # noqa: E402
import render  # noqa: E402

ROOT = HERE.parents[1]
OUT = ROOT / "public" / "screenshots"
RAW = ROOT / "tools" / "out" / "screens"


def py(value):
    """Lua table -> dict / list (recursively)."""
    if hasattr(value, "items") and not isinstance(value, (str, bytes, dict)):
        items = list(value.items())
        if items and all(isinstance(k, int) for k, _ in items) and sorted(k for k, _ in items) == list(range(1, len(items) + 1)):
            return [py(v) for _, v in sorted(items)]
        return {k: py(v) for k, v in items}
    return value


class Session:
    def __init__(self):
        self.lua, self.run = loader.load(render.measure)
        self.run((HERE / "collect.lua").read_text(encoding="utf-8"), "collect.lua", "VlaskyCommerce", None)
        self.run((HERE / "scene.lua").read_text(encoding="utf-8"), "scene.lua", "VlaskyCommerce", None)
        self.names = {int(k): v["name"] for k, v in py(self.lua.globals()["__mock"]["items"]).items() if isinstance(v, dict) and v.get("name")}

    def lua_do(self, code):
        return self.run(code, "shot", "VlaskyCommerce", None)

    def collect(self, *frame_names):
        g = self.lua.globals()
        frames = self.lua.table(*[g[n] for n in frame_names])
        return py(g["__collect"](frames)) or []

    def rect(self, name):
        g = self.lua.globals()
        return py(g["__rect"](g[name]))

    def tooltip(self):
        return py(self.lua.globals().GameTooltip["lines"]) or []


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", action="store_true", help="also write the bare UI renders")
    ap.add_argument("--only", help="comma-separated shot names to write (all are still set up)")
    args = ap.parse_args()
    session = Session()
    OUT.mkdir(parents=True, exist_ok=True)
    if args.raw:
        RAW.mkdir(parents=True, exist_ok=True)
    only = set(args.only.split(",")) if args.only else None
    for shot in compose.SHOTS:  # in order: each shot carries on from the one before
        image, raw = shot.make(session)
        if only and shot.name not in only:
            continue
        image.convert("RGB").save(OUT / f"{shot.name}.png", optimize=True)
        if args.raw and raw is not None:
            raw.save(RAW / f"{shot.name}-ui.png")
        print("wrote", OUT / f"{shot.name}.png")


if __name__ == "__main__":
    main()
