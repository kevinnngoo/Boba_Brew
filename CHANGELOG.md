# Changelog

## 0.7.2 (dev) — Your Menu & Cup Designs
**Not playtested in Studio** (still no Studio here). Results are from the headless suite and the bot playtest.

- **Choose your menu** (📖 Recipe Book):
  - Every known drink has an **✓ On menu / ＋ Add** toggle, and customers only order drinks on your menu.
  - The chalkboard and the daily special follow the menu.
  - At least 3 drinks stay on (`Config/Menu`). New drinks start on the menu.
  - The trade-off is shown in a card at the top of the book:
    - **🎯 Focused menu** (4 or fewer drinks while you know more): +20% XP on every drink, and it's easier to
      get perfect.
    - **💛 Big menu:** more guests find their favourite. They say so ("Ooh, you have my favourite!") and tip
      +2 coins on a good drink.
- **Cup designs** (🎨 Decorate › 🥤 Cups):
  - 12 designs: Classic Clear plus 7 to buy (60–340 coins, by level), with sleeves in dots, stripes, stars,
    hearts and band patterns.
  - 4 are **journal gifts**, given when you become Best Friends with Grandma Lin, Professor Oolong, Coach Riley
    or Duchess Dot.
  - Your design appears on the cup in your hand, in every preview and Recipe Book thumbnail, and on the cups
    guests carry away. At most 9 extra parts per cup.
  - Any design other than the classic adds +2 Cozy.
- Saves get `cups` and `menu` (old saves start with the classic cup and every drink on the menu). Both are
  sanitized, and a cup you don't own can't stay equipped.
- The bots now use both features: one keeps a Focused menu and one buys a cup. The economy sim models the
  favourite tip; its effect is under 1% (Tier 3 at 84.3 min for an average player).
- Preview tool fix: finished drinks in the renders were stuck at the world origin and now sit on the counter.

## 0.7.1 (dev) — Café Style
Decorating now matters for the business, not just the look. **Not playtested in Studio** (still no Studio in
this build environment); results are from the headless suite and the new bot playtest.

- **Cozy rating** for every café (Plain → Cozy → Snug → Charming → Dreamy → Legendary):
  - Points come from furniture, with **variety** counting most: each kind of piece (tables, seats, plants,
    lights, rugs, shelves, signs, decor) and a matching theme set of 4 or 7 *different* pieces.
  - Your own paint and a shop theme count too.
  - Copies past a small limit add nothing (4 for seats, 2 for everything else), so piling up 40 stools
    doesn't work.
  - Each level adds +1 coin tip on every 2–3 star drink, and guests wait 1.5 s longer.
  - The Decorate menu shows the rating, perks, a progress bar and one "💡 Next" suggestion, such as "add a 🏮 light
    (+6)" or "1 more Sakura piece for a matching set (+8)".
  - A toast and confetti mark each new level.
  - Seated guests sometimes comment on what they like ("So many lovely plants!", "Everything matches so
    nicely!"). A bare café gets a gentle nudge.
- **Outside paint:** awning & trim colour (6 options) and roof (6 colours/materials), next to floor, walls and
  apron in the renamed **🖌 Paint** tab. Every visitor sees them. Free to change.
- **Plaza board:** a second list, **🛋 Coziest Cafés**, so decorators get on the board as well as fast
  baristas (top 3 of each).
- **Goal bar fix:** once the next shop expansion is unlocked, the Upgrades goal bar points at it instead of the
  cheapest upgrade. The new bot playtest showed that a player who always buys the cheapest thing never
  expanded in 90 minutes. A bot following the goal bar now reaches Tier 3 at about 62 min.
- **Bot playtest** (`tools/bot_playtest.luau`, part of `test.sh`): 4 bots play 90 virtual minutes through
  the real server code and remotes. They brew, serve, buy, decorate and wander off. The run fails on any thread
  error, stuck customers or staff, negative coins, Bao working while the owner is away, save-sanitize changes or
  NPC leaks. Results go to `docs/bot_playtest_output.txt`. This is not a Studio playtest.
- Test fix found by the bots: the bot's furniture placement now snaps 1×1 pieces to the grid the way the
  client does.

## 0.7.0-rc1 — Friends playtest release candidate
Completes 0.7.0 on top of 0.7.0-dev and keeps everything it had:
- player saves
- recipe and staff ids
- git history

**Not playtested in Studio.** This build environment has no Roblox Studio, no Studio MCP server and no attached
computer (checked at the start of this release). Every result below is from the headless suite, the economy
simulation or approximate preview renders. The owner's Studio checklist is [FRIENDS_PLAYTEST.md](docs/FRIENDS_PLAYTEST.md).

- **Staff polish** ([EMPLOYEES.md](docs/EMPLOYEES.md)):
  - Role aprons with badges; Theo has a bow tie and tray, Bao a cap and shaker.
  - Staff wave and shake.
  - Speech bubbles wait their turn, so they don't overlap.
  - **Theo no longer walks through furniture.** A protected staff lane runs on the café paths, and furniture
    can't be placed on it. Old saves with a piece there get it moved back to storage.
  - A watchdog snaps any staff member back to their post if a routine runs long or errors, so staff can never
    get stuck.
  - Work counters ("Guests greeted / Tables visited / Drinks made") show on each staff card.
  - A 5-level staff mastery system is designed but not built.
- **Bao's anti-AFK rule, reworked.**
  - The activity window grows from 90 s to 120 s.
  - Drinks, serving, the Recipe Lab, decorating and any purchase all keep it fresh.
  - New: the owner must also be **inside their own café**. Leaving the game open in the plaza earns nothing.
- **Customers & journal:**
  - 12 original guests: students, office workers, a tourist, tea enthusiasts, neighbours, a foodie, a
    fashionista and the rare VIP **Duchess Dot**. The three new ones are Coach Riley, Professor Oolong and
    Duchess Dot.
  - A **📔 Journal** menu shows each guest's portrait (a silhouette until you meet them), name, type, favourite
    drink, times met and served, a familiarity level with hearts, and the next reward.
  - Familiarity levels: New face → Friendly (3 serves, +25 🪙) → **Regular** (8 serves) → Best friends
    (20 serves, +80 🪙, a title and a photo).
    - Each Regular brings their own gift: a furniture piece, or a 💌 secret-recipe tip that appears in the
      Recipe Book.
    - Each reward is granted exactly once.
  - Regulars greet you with their own lines, order their favourites more often and leave a +2 loyalty tip.
  - The VIP (about 1 in 30 guests from Lv 4) has a gold order bubble and pays +50% base coins.
- **Rush hour + event framework:**
  - `Config/Events` and the pure `Logic/EventLogic`. Rush hour is the only event enabled. Matcha hour, student
    rush, VIP visit, rainy afternoon, mystery order, festival and catering are documented as disabled designs.
  - Rush hour comes every 14–19 min of **active** play (never in the tutorial, from Lv 2) and lasts 2 minutes.
  - It scales with the shop tier: faster arrivals, +1 queue spot from Tier 2, +20/25/30% coins, and a faster
    Bao at Tier 3.
  - On screen: a gold countdown banner, a start toast with a desk bell and confetti, the existing upbeat APM
    tracks, and an end summary.
  - Studio test tool: "Start rush hour".
- **World:**
  - **8 cafés** (two rows of four) for 8-player servers.
  - New plaza buildings, each opening its menu from a prompt:
    - **Ingredient Market** (new pantry view)
    - **Recipe Library**
    - **Furniture Showroom**
    - **Equipment Store**
  - A **daily specials chalkboard** where each player sees their own special.
  - A **leaderboard corner** for this server only (drinks served).
  - A **festival stage**, labelled "coming soon".
  - Outdoor café tables. The stream moved east.
  - Static parts went from 1,082 to 1,514.
- **HUD:** a fifth menu button (📔 Journal). The result card's bonus line adds "⚡ Rush +N" and "👑 VIP +N".
- **Economy** ([ECONOMY_VALIDATION.md](docs/ECONOMY_VALIDATION.md)):
  - The sim now models guests, the journal and rush hour.
  - Average player: first recipe 4.7 min, first purchase 4.1, first hire 29.8, Tier 3 84.8. Skilled player:
    Tier 3 at 47.6 min.
  - Journal thresholds were raised and rush spacing widened after the first sim run showed both were too
    generous.
- **Save data** (additive only; `DataSchema.Version` unchanged): `journal`, `hints`, `titles`, `photos`,
  `staffWork` and `stats.rushes`, all sanitized.
- **Audio:** an audit of every game moment against existing licensed assets ([AUDIO_ASSETS.md](docs/AUDIO_ASSETS.md)).
  No new asset IDs, and none of it has been listened to in Studio.
- **Verification (headless):**
  - unit 114/114
  - smoke 28/28
  - e2e 22/22 (new checks: staff routes and watchdog, journal rewards granted once, rush hour starting only
    during active play, the leaderboard)
  - layout 836 checks, 0 problems, with the 5-button row on 9 devices
  - 17 preview renders refreshed

## 0.7.0-dev — Staff & the Boba Café
First part of the owner's v0.7 roadmap (employees / customers / management). **Not playtested in Studio:** there is
no Studio in the build environment.
- **Staff.** Three employees, each hired once with coins. There are no wages, so a player's savings never drain.
  Each one stands in the shop wearing a cream apron with their name on it.
  - **Mika the Cashier** (Tier 2, Lv 3, 180 🪙): greets every guest who orders. +45 s customer patience and
    +1 tip on 2- and 3-star drinks.
  - **Theo the Server** (Tier 2, Lv 4, 400 🪙): when a seated guest finishes their drink, Theo walks over, says
    goodbye and collects a 2 🪙 tip.
  - **Bao the Junior Barista** (Tier 3, Lv 6, 900 🪙): takes the **second** guest in line to the new pickup window
    and makes them a starter drink in about 30 s.
    - Deliberately weaker than playing yourself: starter recipes only, a fixed 2-star cup, 45 % of the coins,
      and no XP, mastery, streak or "served" stats.
    - Bao only starts a drink while you did a drink action in the last 90 s, so leaving the game open does not
      earn coins.
- **Tier 3 "Boba Café"** (Lv 6, 1500 🪙):
  - a third guest can queue
  - a pickup window with a striped mini-awning and a "🧋 Pickup" sign
  - a "☕ Boba Café ☕" sign above the shop
- **Upgrades menu:** a new "👩‍🍳 Staff" section. Each card shows one of four states:
  - why the staff member is locked: it needs a shop tier, or a level
  - a Hire button (grey while you can't afford it)
  - "✓ On shift" once hired
- **Toasts:** "Bao made a Classic Milk Tea for a guest! +6 🪙". Theo's seat-tip toast shows at most every 25 s; the
  coins count every time.
- **Studio test tools:** "Tier 3 + all staff" jumps a test account to a full café.
- **Save data:** new fields `employees` (a set of hired ids), `stats.helped` and `stats.seatTips`. Old saves get
  them automatically, and the sanitizer drops anything that isn't `true`. DataSchema.Version is unchanged.
- **Under the hood:**
  - Rules live in the pure `Logic/EmployeeLogic` and `ShopSession` (hire, perk, helperOrder, helperServe,
    seatTip). Tuning is in `Config/Employees.luau`.
  - `EmployeeService` spawns the staff and runs their routines.
  - CustomerService gained small hooks: `ordered` / `sipDone` listeners, helperCandidate, toPickup and handOff.
    It now uses one shared "enjoy your drink" flow for player and helper serves.
  - Upgrade and staff perks are now summed in one place: `ShopSession:perk`.
- **Economy simulation** now hires staff and expands to Tier 3. Average player: first hire about 35 min, Tier 3
  about 93 min. Skilled player: about 21 min and about 52 min. The Cashier's price was lowered from 250 to 180 to
  land the first hire inside the spec's 20–35 min window.
- **Verification:**
  - 95 unit tests (13 new for staff and Tier 3).
  - smoke 26/26 (a new staff menu check).
  - e2e 19/19 (new: hiring gates, NPCs, Tier 3, helper only while you play, seat tips, the Studio "staff" tool).
  - layout 836 checks, 0 problems.
  - Two new preview renders: [11](docs/preview/11_boba_cafe_tier3.jpg) and
    [12](docs/preview/12_pickup_window.jpg).
  - **Nothing here has run in Roblox Studio.**

## 0.6.0 (dev) — Café life, game feel & customization
Built from the owner's v0.6.0 brief. Their scope fallback was applied: employees, customer journal / regulars /
rush hour, multiplayer features and the 8-plot town move to 0.7+. **Not playtested in Studio:** there is no Studio
in the build environment (see "Verification" below).
- **Drink prep feel:** fruit pieces float in fruit drinks (strawberry, mango, peach, honeydew, lychee, blueberry).
  Milk swirls into existing tea, syrups drip down the cup wall, and each pour throws a splash ring. While shaking,
  the cup hides inside a metal shaker shell, then pops out. The sealer plate presses the lid on, and the finished
  cup spins on presentation. The served cup appears on the result card. Seated customers take 2–3 sips (with
  hearts for perfect drinks) before leaving.
- **Audio:**
  - Three SoundGroups (Music, Effects, **Ambience**), each with its own saved slider.
  - The music playlist grew from 6 to 12 tracks (lo-fi beds, solo piano, café jazz), with 2-second crossfades.
    In rain it leans to the piano tracks, at night to the jazz.
  - Ambience beds: birds by day, rain on the window, café murmur while a customer is in.
  - A door chime plays for each new customer.
  - Pour sounds now differ by ingredient type (milk pour, syrup drip, plop, foam).
  - New sounds for coin tips, opening the recipe book, buying a recipe, mastery/collection, and placing furniture.
  - A spam guard skips repeats of the same sound.
  - 17 new IDs, all from Roblox's licensed partner accounts, all measured. **None have been listened to.**
  - `test.sh` fails if an ID is missing from docs/AUDIO_ASSETS.md.
- **Boba Bay atmosphere:** a 20-minute day/night cycle (night is the short, cozy part). Gentle rain windows are
  about 25% of the time and the same on every server. Lamps and furniture lights brighten at night, café windows
  glow warm, and the sky dims and hazes in rain. Rain particles follow the camera (lighter with reduced motion).
  Studio test tools gain "Rain on/off" and "Day/night".
- **Café decorating:**
  - 34 furniture pieces across the six themes (Strawberry Milk, Matcha Garden, Taro Dream, Brown Sugar,
    Sakura Blossom, Minimalist Tea House) and 8 categories: tables, seats, plants, lights, rugs, shelves,
    signs, decor. Pieces mix freely across themes.
  - Pieces are bought into storage, then placed on a 2-stud grid. Turn, move and store them.
  - A see-through preview glows green or red, using the same rules the server enforces. Pieces can only go in
    the front yard or the window corner, never on customer walk lines, seats, side doors or the work area.
    Rugs can go under furniture. The limit is 40 per café.
  - Floor and wall finishes (6 each) and 6 barista apron colours. All are free.
  - **Café name** on the shop sign:
    - 3–20 characters: letters, numbers, spaces and ' & - ! . only.
    - Filtered by Roblox TextService before anyone sees it, re-filtered on every join, and never shown
      unfiltered. If filtering fails, the default sign shows.
    - 30-second rename cooldown, plus an "idea" button with safe preset names.
  - New players get a free fern and chair.
  - Everything saves.
- **Recipe Lab** (on the shaker bench): tests the drink in your hands against the normal catalog without using
  it up. It discovers secrets (the reward is paid once, shared with seal-discovery), names known and learnable
  recipes, keeps above-level secrets unnamed, and for near misses gives "you're on the trail: 2 of 3 right" plus
  a nudge and the book hint. There is no randomness and nothing to buy. It's hidden during the tutorial.
- **Figma:** the BrownSugar (#835F49) and InkSoft (#786256) variables were updated to the 0.5.0 code values. No
  layer used the old colours as raw paint.
- **Version** 0.6.0 (dev) in Settings.
- **Tests:**
  - 83 unit (+19): Weather, Furniture, RecipeLab.
  - 25 smoke (+4): drink feel and audio, atmosphere, Decorate UI flow, Recipe Lab.
  - 17 e2e (+3): weather/lamps/windows, decorating incl. filtering and rate limits, lab discovery once.
  - 836 layout checks: the new decor bar on 9 devices.
  - The API table now covers ParticleEmitter, Highlight, TextBox and TextService.
- **Verification:** all of the above is headless (mocked Roblox). Rendering, sound, physics, input, DataStores and
  text filtering have **not** been run in Roblox. See docs/TESTING.md B35–B52 for what to check in Studio.

## 0.5.0 — Boba Barista Simulator spec, part 1
The owner's full spec ("Boba Barista Simulator") was adopted. We are evolving this codebase, not restarting it;
see docs/SPEC_STATUS.md for coverage of every section and the milestone plan.
- **Name:** Boba Barista Simulator, set in **Boba Bay** (`Config/Version.luau`). DataStore names are unchanged, so saves carry over.
- **Recipes:** 15 → 28. 6 starter / 8 intermediate / 8 advanced, matching the spec's list, plus 6 secret signature drinks
  (new: Moonlight Matcha, Sunset Pearl, Cloud Nine). Existing ids are kept; some were renamed (Rainbow Pearl → Galaxy Fruit
  Tea, Blueberry Cloud → Blueberry Matcha, Strawberry Cloud → Strawberry Dream, Chocolate Boba → Chocolate Milk Tea).
- **Ingredients:** the spec's full list. New: oat milk, coconut milk, honeydew, ube, vanilla, golden pearls, crystal boba, cheese foam,
  red bean, plus honey, caramel and sakura. Every milk now draws as the creamy top layer.
- **Recipe mastery** (Bronze / Silver / Gold), **collections** (a title per book section), **daily special**, **perfect streak**,
  **personal-best service time**. All of these are server-side rules in ShopSession/EconomyLogic.
- **Recipe Book:** grouped by section, with collection progress, perfect count, mastery progress, best time and the special starred.
- **Result card:** one bonus line (🔥 streak / ⭐ special / 🏅 mastery). Milestone toasts queue after the card instead of on top of it.
- **Chalkboard:** at most 16 cells. Today's special comes first, in gold, then the newest drinks, then "+N more in your Recipe Book".
- **Settings** shows the version. `RELEASE_MANIFEST.json` is generated by `scripts/release_manifest.py`.
- **Balance:** new Lv 2 starter (Jasmine Milk Tea, 45 coins) brings the average player's first new recipe from 9.3 to 4.6 min (spec target ≤ 5).
- **Accessibility:** InkSoft and BrownSugar darkened slightly so all text passes WCAG AA. A unit test now enforces it.
- **Docs:** renamed to the spec's names (ECONOMY, TESTING, AUDIO_ASSETS, ROADMAP). New: SPEC_STATUS, SECURITY, ART_DIRECTION,
  and RECIPE_CATALOG (generated from config on every test run).
- Tests: 64 unit (+16), 21 smoke (+2), 14 e2e, 722 layout checks. **Not playtested in Studio.**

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
