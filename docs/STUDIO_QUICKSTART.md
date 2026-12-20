# Studio quickstart (first playtest)

## 1. Get the game into Studio
**Fastest:** open the `BobaBaristaSimulator.rbxlx` file Claude sent you in chat (built with Rojo 7.4.4 from `main`).
Double-click it, or in Studio use File → Open from File.

**From the repo (≈10 min, once; use this to get newer changes):**
1. Install **Rokit**: https://github.com/rojo-rbx/rokit (one installer).
2. In a terminal, in this repo folder: `rokit install` (installs the pinned Rojo 7.4.4).
3. Build the place: `rojo build -o BobaBaristaSimulator.rbxlx`, then double-click `BobaBaristaSimulator.rbxlx` to open it in Studio.
   (For live editing later: install the Rojo plugin in Studio, run `rojo serve`, click *Connect*.)
4. Optional, to test saving: *File → Game Settings → Security → Enable Studio Access to API Services*
   (needs the place published to your account first; otherwise it runs in memory-only mode, which is fine).

## 2. Play
Press **Play** (F5). You appear behind your shop's counter; a customer walks up within ~10 s and the
coach tells you where to go. Make the Classic Milk Tea: Brewer → Fridge → Ice & Sugar → Shaker → Counter.

## 3. Shortcuts for testing (Studio only)
**⚙ Settings → 🧪 Studio test tools**: +1,000 coins · Level up · Skip tutorial · Replay tutorial ·
Wipe my save (tap twice). They only exist inside Studio; live servers never create them, and Studio
saves use a separate DataStore from live players.

Fast route to see everything: *Level up* ×3, *+1,000 coins*, then Upgrades → **Expand** (patio + 2-customer
line) and 🎨 **Decorate** (themes).

## 4. What to look at (full list: TESTING.md section B)
- **Output window** (View → Output): any red errors? Copy them into a note — that's the most useful thing.
- Does every station open, work, and close with ✕? Does the cup in your hand change?
- Sounds: anything too loud, harsh, or missing? Music changes track when one ends?
- Phone layout: *Test → Device* emulator → iPhone SE / iPhone 14 (landscape). Anything overlapping?
- Two players: *Test → Clients and Servers → 2 players → Start*. Each gets their own shop?
- Does making a drink feel fun? Would you make another one?

## 5. Telling me what broke
For each problem: what you did → what happened → what you expected, plus any red Output text.
Screenshots help. Rough notes are fine.
