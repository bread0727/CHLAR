# 聯合鐵路 Allied Railways — Signage Control Dashboard (`CHLAR`)

Permanent GitHub-hosted signage assets, **auto-updating `live/` links**, and a 4-tab **PictureSign Control Dashboard** for **Allied Railways (AR)** on the Shared Railway Network (Minecraft Java 1.21.4 Paper, **PictureSign / SignPicServer**).

## Live Dashboard
Open **`https://bread0727.github.io/CHLAR/`** (after enabling GitHub Pages under **Settings → Pages → Branch: `main` / `/ (root)`**) to:
1. **Platform Sign Builder:** Visually assemble 8×1 modular overhead strips, 6×1 track-wall boards, and 1×2 pillar nameboards, toggle **Auto-Updating (`live/`) vs Fixed Station** links, and copy as plain URL, `#WxH` tag, or `/signpic setall`.
2. **Line Explorer & Global Search:** Search all 180 AR stations in English, Traditional Chinese, or Hiragana, and copy links for an entire line on one screen.
3. **SignPicServer Bulk Tools & Pins:** Build `/signpic replaceall` & `/signpic refresh` commands and pin your favorite sign links.
4. **Live Database Recheck & Visual Editor:** Compare the live railway database against this repo (using browser-only `localStorage` keys — zero secrets in GitHub), copy an update prompt, or visually edit Hiragana readings and `1×2` pillar colors.

## Auto-Updating Links (`signs/<LINE>/live/`) vs Fixed Links
* **Auto-Updating (`live/`) — Recommended for standard platforms:**
  * `<LINE>_To_Forward.png` / `<LINE>_To_Backward.png` — Always points to the line’s current termini.
  * `<LINE>_<Station>_NS_Forward.png` / `_Interchange_Forward.png` / `_TrackWall_Forward_R.png` (and `Backward` / `L`) — Always points to the current next station.
  * **When a new station or terminus is added to the database and re-synced**, the image at the **same exact URL** is overwritten automatically — run `/signpic refresh <group>` in-game and every sign updates with zero link changes!
* **Fixed Station (`overhead/` & `trackwall/`):**
  * Station-named links (e.g., `A16_To_LuminarisHarbour.png`) stay locked to that exact station — ideal for short-turns or custom intermediate destinations.

## Regenerating Locally (Windows PowerShell)
```powershell
# Re-sync from railway database (set credentials in local shell only — never commit keys!)
$env:AR_SUPABASE_URL = "https://<project>.supabase.co"
$env:AR_SUPABASE_ANON_KEY = "<anon-key>"
powershell -ExecutionPolicy Bypass -File .\scripts\sync_database.ps1

# Re-render all 49 AR lines (fixed + live/ auto-updating + manifest.json)
powershell -ExecutionPolicy Bypass -File .\scripts\render_signage.ps1 -AllLines
```
