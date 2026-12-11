# goomui: rules for agents

goomui is the Ashita v4 addon that goes with GoomSwap. The same owner, rules and workflow apply as in **ary1l/goomswap**: read its `CLAUDE.md` (the branch `dev`) first, especially the State section.

In short:
- **Work only on `dev`.** Never push to `main` or open a PR to it unless the owner says so in that chat.
- **Never bump `addon.version`** in `goomui.lua` without the owner asking for a release.
- **Verify every game or Ashita fact** against bgwiki, ffxiah, ffxiclopedia, atom0s' XiPackets, or Thorny's and atom0s' Ashita docs. Don't guess; ask.
- **Commit subjects are the players' "What's new"**: one plain line per change, starting with the area (e.g. `Hotbars: ...`).
- **Before pushing:**
  - Run `luajit -bl` on every changed file; it must compile.
  - Make sure there are no new stray globals.
  - Run `git pull --ff-only origin dev`.
- **Pictures** live on the orphan branch `assets`. Don't add them to dev.
- **Settings:** each character's settings are in `config/addons/goomui/<Name_ID>/`.
  - Hotbars are in `hotbar.lua`; goomui re-reads it within about 2 s.
  - Saved job layouts are in `config/addons/goomui/hotbar_jobs/`.
- **Hand off:** update the State section in goomswap's `CLAUDE.md` with goomui's changes too.
