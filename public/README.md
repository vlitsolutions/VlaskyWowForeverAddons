# Public page kit

Everything needed for the addon's page on CurseForge and Wago.

| File | Where it goes |
|---|---|
| `names.md` | Four name options with a recommendation. The chosen one goes in the project name. |
| `summary.txt` | CurseForge **Summary** (one line, shown in search results) and Wago's short description. |
| `description.md` | CurseForge **Description** (switch the editor to Markdown) and Wago's description. Its first line is the name, so change it if you pick another. |
| `logo-400.png` | CurseForge **avatar**. It needs a square PNG of at least 400 × 400. |
| `logo-512.png`, `logo-1024.png` | Wago, GitHub, Discord, or anywhere a larger logo is wanted. |
| `logo.svg` | The logo's source, for other sizes: `rsvg-convert -w 256 -h 256 logo.svg -o logo-256.png`. |

The logo is original artwork (a coin with a balance scale, a Waylaid-style crate and a sealed writ). It uses no Blizzard art or game logos, which CurseForge doesn't allow in avatars. It has no text, so it works with any of the names.

## Before publishing

- **License:** choose "All Rights Reserved" to match `AGENTS.md`.
- **Screenshots:** add three to five from the game: the writs tab, the AH Craftsman tab, the buy dialog, and the Recipes tab with a recipe opened.
- **File:** zip the `VlaskyCommerce` folder itself, so the zip contains `VlaskyCommerce/VlaskyCommerce.toc`. Keep `AGENTS.md` and `README.md` inside it.
- **Game version:** pick WoW: Forever (Interface 16001).
