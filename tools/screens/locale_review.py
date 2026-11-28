#!/usr/bin/env python3
"""Bare renders of HCraft in another client language, to check that translated labels fit.

    python3 tools/screens/locale_review.py deDE     # writes tools/out/locales/deDE-*.png

Same offline session as the page screenshots (scene.lua), with the mock client set to that
language. Item names stay English here (the mock only knows English names); everything HCraft
writes itself is translated.
"""
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

import compose  # noqa: E402
from make_screens import Session  # noqa: E402

OUT = HERE.parents[1] / "tools" / "out" / "locales"


def main(locale):
    OUT.mkdir(parents=True, exist_ok=True)
    session = Session(locale)
    for tab in ("writs", "crates", "recipes"):
        session.lua_do(f'''
          local M, ns = __mock, __ns
          if not ns.UI.MainWindow:IsShown() then ns.UI.MainWindow:Toggle() end
          ns.UI.MainWindow:Select("{tab}")
          M.Advance(0.2)
        ''')
        compose.UIShot(session, ["HCraftFrame"]).img.save(OUT / f"{locale}-{tab}.png")
    for i in (1, 2):
        session.lua_do(f'''
          local M, ns = __mock, __ns
          if ns.UI.MainWindow:IsShown() then ns.UI.MainWindow:Toggle() end
          M.FireEvent("AUCTION_HOUSE_SHOW")
          __scene.ahf:Show()
          M.Advance(0.2)
          M.Click(_G.HCraftAHTab{i})
          M.Advance(0.5)
        ''')
        compose.ah_shot(session).img.save(OUT / f"{locale}-ah{i}.png")
    session.lua_do('''
      local M, ns = __mock, __ns
      local writ = ns.Writs:Get(264031)
      local item = ns.Items:GetID(writ.name)
      M.searchResults[writ.itemID] = { commodity = false, list = { { 1480, 1 }, { 2150, 1 } } }
      M.searchResults[item] = { commodity = false, list = { { 1890, 1 }, { 2400, 1 } } }
      ns.UI.AuctionTabs.BuyDialog:Open("writ", writ)
      M.Advance(8)
    ''')
    compose.UIShot(session, ["HCraftBuyDialog"], pad=10).img.save(OUT / f"{locale}-buy.png")
    print("wrote", OUT / f"{locale}-*.png")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "deDE")
