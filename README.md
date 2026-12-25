# 聯合鐵路 Allied Railways — Signage Repository

Permanent GitHub-hosted signage assets and generator for **Allied Railways (AR)** on the Shared Railway Network (Minecraft Java 1.21.4 Paper, **PictureSign / SignPicServer**).

## What’s Included
* **49 Allied Railways lines** (`A1`–`A52`, `α1`–`α8`, `β1`–`β2`, `δ1`–`δ4`; integrated corridor `CO` excluded).
* **3 Sign Families (rendered at 2× resolution — crisp on PictureSign):**
  1. **Platform Overhead Wayfinding (`signs/<LINE>/overhead/`):**
     * `<LINE>_P<N>.png` (`2×1`) — Line circle badge + line names + platform number
     * `<LINE>_To_<Station>.png` (`1×1`) — Trilingual destination (`To` / `往` / `行`)
     * `<LINE>_Via_<L|R>_<Station>.png` & `<LINE>_Via_<L|R>.png` (`1×1`) — Trilingual via + directional chevrons
     * `<LINE>_NS.png` (`1×1`) — `Next Station :` / `下一站：` / `次は：`
     * `<LINE>_NS_<Station>.png` (`1×1`) — Trilingual next station name
     * `<LINE>_Interchange_<Station>.png` (`2×1`) — Color-coded interchange badges (auto-pulled from server DB)
     * `Blank_<LINE>.png` (`1×1`) — Spacer tile
  2. **Station Pillar Nameboards (`signs/<LINE>/pillar/`):**
     * `<Station>_<LINE>.png` (`1×2`) — Left line-color stripe + vertical Traditional Chinese & Hiragana + English (custom per-station background colors via `data/station_styles.json`)
  3. **Platform Track-Wall Next Station Boards (`signs/<LINE>/trackwall/`):**
     * `<LINE>_<Station>_to_<Next>_<R|L>.png` (`6×1`) — 45° chevron running-in board in both Right (`R`) and Left (`L`) directions (left-aligned text on both), plus `<LINE>_<Station>_Terminus_<R|L>.png`
* **Interactive Builder (`index.html`):** Enable **GitHub Pages** (`Settings → Pages → Deploy from branch: main / root`) to browse all lines, preview assembled platforms, copy PictureSign URLs, and generate `/signpic replaceall` / `/signpic refresh` commands in one click.

## Easy Destination / Sign Replacement (PictureSign + SignPicServer)
* **Swap a destination across an entire line in one command:**
  ```text
  /signpic replaceall <old-To-URL> <new-To-URL>
  ```
* **Update text/color/interchanges in place:** Edit `data/hiragana.json` or `data/station_styles.json` (or sync the DB), regenerate, push to GitHub, then run:
  ```text
  /signpic refresh <group>
  ```

## Regenerating Locally (Windows PowerShell)
```powershell
# Preview sheet only
powershell -ExecutionPolicy Bypass -File .\scripts\render_signage.ps1 -PreviewOnly

# Regenerate specific line(s)
powershell -ExecutionPolicy Bypass -File .\scripts\render_signage.ps1 -Lines A1,A16

# Regenerate all 49 AR lines + manifest.json
powershell -ExecutionPolicy Bypass -File .\scripts\render_signage.ps1 -AllLines
```

## Syncing from the Railway Database
Credentials are never stored in this repo. Set them in your local shell session before syncing:
```powershell
$env:AR_SUPABASE_URL = "https://<project>.supabase.co"
$env:AR_SUPABASE_ANON_KEY = "<anon-key>"
powershell -ExecutionPolicy Bypass -File .\scripts\sync_database.ps1
```
