# Changelog

## 0.4.2 — First playtest fixes + celebration
From the owner's first Studio playtest (screenshots):
- **Fixed: "▼ Tea Brewer" marker floated beside the kettle, over the wall.** The kettle is a Roblox
  cylinder turned upright, so its "up" is sideways; the marker (and the floor ring) used the part's own
  size/axes. Both now use the part's world-space bounding box; the marker hangs on an upright invisible
  anchor just above the station's real top. Regression test covers every shop.
- **Order bubble redesigned:** compact card just above the head (lid-colour cup badge, drink name, ingredient
  icons), drawn on top so the shop sign can't cut it off. Cup/ice/sugar details stay in the HUD ticket.
  While a customer is talking, the card steps aside and comes back after.
- **Less glare:** softer sun, slight negative exposure, much less haze, a little desaturation and more
  contrast, weaker bloom; theme walls/awnings toned down from near-white.
- **Chalkboard menu:** gold "☕ Menu ☕" title, one row per drink with its lid colour and ingredient icons,
  two columns past 6 drinks so every recipe fits.
- **Order ticket:** 8 steps now fit on one row (bubbles shrink to 26–30px); the seal step is 🧋 (🔒 means
  "locked" everywhere else).
- **Celebration:** coins fly from the result card into the 🪙 pill (it pops as they land); confetti for the
  first drink and every 3-star cup; hearts float up from happy customers (more for better drinks).
  All respect Reduced motion.

## 0.4.1 — Trail, ring and the compact Brewer
- **Guide trail:** during the first drink, a wave of glowing dots on the shop floor leads from you to the
  next station (stops 3.5 studs short; hides once you're within 7 studs). Client-only parts that never
  collide, block clicks or catch raycasts.
- **Station ring:** a soft breathing gold halo around the next station, shown with the ▼ marker.
- **Compact Brewer sheet (Figma P3):** 600×224 instead of 700×340 so the shop stays visible. Teas are
  square tiles in one row (wanted tea first, gold, "Wants this!"), the steep meter sits beside a big
  HOLD button, and the order line is one short line. Other stations keep the full panel.
- HUD layout reads the panel's real size (stats/coach hiding, chat avoidance); it re-runs when the
  panel switches between compact and full.
- First real Rojo 7.4.4 build of the project: builds cleanly; every script lands in the expected service.
- Tests: compact Brewer sizes/tiles/HOLD placement; trail geometry (on the floor, toward the station,
  stops short, hides when close, ring only after the first drink); layout test adds a full-size panel
  pass (722 checks).

## 0.4.0 — The first minute (designed in Figma)
Design file: https://www.figma.com/design/0sindhJyxZGN6L9DJGLYhp (row ① = the old HUD, row ② = this).
- **Welcome banner** for a brand-new player: "WELCOME TO <name>'s Boba ☕", fades after 3 s.
- **Reveal one thing at a time:** before the first serve only the coin pill and ⚙ show; 💗, Lv and the
  Recipes/Upgrades/Decorate buttons appear (with a pop) after the first drink. No empty "waiting" card.
- **Coach chip:** mascot + one short line (≤ ~7 words) + "Step N of M"; replaces the long sentences.
  "Skip tutorial" moved from the screen into ⚙ Settings.
- **Order ticket:** an icon strip (green ✓ done, gold = now) plus one "Now: …" line, instead of
  up to 10 text rows. Wrong extras still listed. Budgeted in pixels so it never reaches the jump button.
- **Brewer & pickers:** the ingredient the customer wants is a gold tile with a "Wants this!" badge and
  sorted first; during the first drink the other unlocked choices are faded (still tappable).
- **First serve:** world dims, one "Next customer ➜" button, waits for the tap. Later results keep
  auto-closing but also get the button.
- **Goal:** the 🛠 Upgrades button shows a progress bar toward the cheapest upgrade you can buy and a
  NEW! badge once you can afford it.
- **Next marker:** gold pill with the station name and a big ▼.
- Tests: new smoke check walks the whole first minute; layout test adds a brand-new-player pass
  (found the banner under the phone thumbstick and the desktop chat — fixed).

## 0.3.2 — Studio test tools
- Settings → 🧪 Studio test tools: +1,000 coins, level up, skip/replay tutorial, wipe save (two taps).
  Server creates the remote only when `RunService:IsStudio()`; live servers never have it (tested).
- docs/STUDIO_QUICKSTART.md for the first playtest.
- Village spawn pad on the plaza's south edge: before your save loads you no longer appear inside
  the fountain at the world origin (Rojo-built places have no SpawnLocation). Old spawns are removed.

## 0.3.1 — Sign fixes found by preview renders
- Shop name signs, the Tier 2 plaque, the menu board, storefront and garden signs drew their text
  on the side facing away from players (SurfaceGui `Front` is the part's −Z face). Now on `Back`.
- Menu board moved right of the Mix-in Fridge, which was hiding half of it from the barista.
- New smoke check: every shop sign and menu board faces its viewer (mutation-tested).
- `tools/preview`: approximate three.js renders of the real world build; images in `docs/preview`.

## 0.3.0 — Sound (unreleased, not yet listened to in Studio)
- 16 sound effects, a 6-track shuffled shop playlist and a birds ambience loop, all from Roblox's
  licensed partner library (ProSoundEffects, APMOfficial). Volumes normalised from measured loudness;
  long files play only a window (`PlaybackRegion`). See docs/ASSET_REGISTRY.md.

## 0.2.0 — Phase 2 start + hardening (unreleased, not yet Studio-tested)
- **Customer line:** customers now queue (1 at Tier 1, 2 at Tier 2), shuffle forward, and only the
  front customer's patience runs. Served customers sit at a free seat or wave goodbye.
- **Tier 2 shop expansion** ("Neighborhood Boba Shop", 550 coins, Lv 3): patio deck, planters,
  lanterns, 2 extra tables/seats, longer line. Shown as a savings goal at the top of Upgrades.
- **Decorate menu:** 8 shop colour themes (Classic free; 250–550 coins, Lv 2–6), shown as labelled
  swatches; buy once, switch any time. Purely cosmetic, server-validated, saved.
- **Mobile/desktop layout rewrite:** HUD lays out in the ScreenGui safe area and keeps clear of
  the chat window (desktop), thumbstick and jump button (touch). Menu row sits between the
  thumbstick and jump zones and shrinks to fit; the coach moves top-left when there is room;
  the order card has a line budget (collapses finished steps, "…and N more", summarised extras).
  While a station panel is open the touch controls and menu row hide, the stat pills hide on
  short screens, and on small desktop windows the panel shrinks below the chat window.
  Player list and backpack core GUIs are disabled.
- **Bug fixes:** every order stayed a forced, never-expiring tutorial order until "Got it" was
  tapped (now only the first order); RateLimiter captured the clock at construction; stale
  session lock if a player left during data load; play time now saved; NaN guard on NPC turn.
- **Economy:** max level 15 (was 10); tier 2 tuned so goal-savers expand at ~25–65 min.
- **Tooling:** Roblox mock now validates every property/method/enum against the real API dump;
  coroutine virtual-time scheduler; new server end-to-end test (12 scenarios), HUD layout test
  (9 devices × 2 scenarios × 2 worst cases), unit tests now 46.

## 0.1.0 — Phase 1 vertical slice (unreleased, not yet Studio-tested)
- Procedural pastel village: plaza, fountain, cherry trees, lanterns, stream & bridge, district storefronts.
- Six player shops with six stations: Tea Brewer, Mix-in Fridge, Topping Bar, Ice & Sugar, Shaker & Sealer, Counter.
- Interactive preparation: cup choice, hold-to-steep tea minigame, mix-ins & toppings (tap to add/remove),
  ice & sweetness selectors, 3-tap rhythm shake, sealing; animated 3D cup preview (pour, drop, blend, lid, straw).
- 12 recipes + 3 secret discoverable recipes, all data-driven; recipe book with 3D thumbnails.
- 9 customer personalities with expressive faces, order bubbles, gentle remake requests, seating.
- Coins/XP/levels, 6 upgrades (2 cosmetic, visible in your shop), recipe learning.
- Tutorial coach that teaches through play; skippable; resumable.
- Session-locked DataStore saves with migration, retries, autosave, shutdown handling.
- Server validation: rate limits, ownership, distance, min minigame durations, duplicate-serve prevention.
- Analytics funnel (AnalyticsService), monetization scaffold (disabled), audio registry (IDs pending).
- Tooling: Luau test runner, 43 unit tests, 11 headless smoke tests, economy simulation.
