# Public page kit

Everything needed for the addon's page on CurseForge and Wago.

| File | Where it goes |
|---|---|
| `names.md` | The official name (HCraft - Writs, Waylaid & Commerce Authority Broker), where it's used, and the options that were weighed. |
| `summary.txt` | CurseForge **Summary** (one line, shown in search results) and Wago's short description. |
| `description.md` | CurseForge **Description** (switch the editor to Markdown) and Wago's description. Its first line is the name, so change it if you pick another. |
| `logo-400.png` | CurseForge **avatar**. It needs a square PNG of at least 400 × 400. |
| `logo-512.png`, `logo-1024.png` | Wago, GitHub, Discord, or anywhere a larger logo is wanted. |
| `logo.svg` | The logo's source, for other sizes: `rsvg-convert -w 256 -h 256 logo.svg -o logo-256.png`. |
| `screenshots/` | Six 1920 × 1080 feature images with captions, for the CurseForge / Wago gallery. |

The logo is original artwork (a coin with a balance scale, a Waylaid-style crate and a sealed writ). It uses no Blizzard art or game logos, which CurseForge doesn't allow in avatars. It has no text, so it works with any of the names.

## The screenshots

They're rendered from the addon's own interface: `tools/screens/make_screens.py` runs the addon in the offline mock with a made-up play session and draws every frame, then adds the captions. The layout, columns and wording are the addon's, but the fonts, icons and window art are stand-ins, and the prices are invented. Each image says "Illustration" in its corner. Swap them for real in-game captures (with the same captions) when there are some.

Re-make them after a UI change with `python3 tools/screens/make_screens.py`.

## Before publishing

- **License:** choose "All Rights Reserved" to match `AGENTS.md`.
- **Screenshots:** upload `screenshots/1-writs.png` … `6-tooltips.png` in order, or real captures of the same views.
- **File:** zip the `HCraft` folder itself, so the zip contains `HCraft/HCraft.toc` (`python3 tools/package.py` does this). Keep `AGENTS.md`, `README.md` and `CHANGELOG.md` inside it.
- **Changelog:** paste the version's entry from `HCraft/CHANGELOG.md` into the file's Changelog box, switched to Markdown. `python3 tools/package.py --changelog` prints it.
- **Game version:** pick WoW: Forever (Interface 16001).
