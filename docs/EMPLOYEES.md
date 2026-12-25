# Staff (0.7.0): design notes

Mika (Cashier), Theo (Server) and Bao (Junior Barista) keep their ids, perks and prices from 0.7.0-dev. Staff
have no wages, so a player's coins never drain while they're away. Tuning lives in `src/shared/Config/Employees.luau`.
The rules are in `Logic/EmployeeLogic`, `Logic/ShopSession` and `Logic/StaffRoute`. The NPCs live in
`Services/EmployeeService`.

## Looks and animation (rc1)
| Role | Apron | Badge | Props |
|---|---|---|---|
| Cashier (Mika) | cream | 🧾 | none |
| Server (Theo) | dark brown | 🍽️ | bow tie and a tray in the left hand |
| Junior Barista (Bao) | taro | 🧋 | cap, and a shaker in the right hand |

- **Name tag:** each staff member wears one with their badge.
- **Waving and shaking:** the right arm hangs on a `Weld` that is tweened. Staff wave when greeting and saying
  goodbye, and Bao shakes while making a drink.
- **Speech bubbles:** placed higher than the customers' (y 4.8), with the apron colour as the outline.
  - A bubble waits for the guest's own line to finish.
  - Staff wait their turn between each other (2.6 s gap), so bubbles don't stack.

## Movement: furniture-proof lanes, no pathfinding
- In 0.7.0-dev, Theo walked a straight line to the seat, through any furniture the player had placed.
- **rc1 adds a staff lane** to `CafeLayout.Paths`: post → (-5, 26) → (0, 24). The lane counts as a path, so
  **furniture can no longer be placed on it**. Old saves with a piece on the lane get that piece returned to
  storage by `FurnitureLogic.sanitize`.
- `StaffRoute.toSeat` builds post → corner → hub → beside the seat. Every leg lies on a path, and a unit test
  checks this for all 8 seats.
- It costs nothing at runtime: there's no PathfindingService, only a few tweens per visit.

## Never stuck
- **Routine watchdog:** each routine has a time limit (Server 40 s, Junior Barista 120 s, Cashier 12 s). If the
  limit runs out or the routine errors, the staff member snaps back to their post and is freed.
- **Idle snap-back:** an idle staff member standing more than 1 stud from their post snaps back on the next
  1 s tick.
- e2e test: Theo moved away by hand is back at his post within 3 s.

## Bao's activity rule (evaluated for rc1)
The 0.7.0-dev rule was: Bao only starts a drink if the owner did a *drink action* in the last 90 s. Two issues:
- Players who were decorating, running the Recipe Lab or managing staff counted as "idle".
- Standing anywhere with the game open (even in the plaza) still allowed help if you had poured a cup recently.

**rc1 rule** (`EmployeeService.ownerWorking`). Both of these must be true:
1. **Recent activity, within a 120 s window.** These refresh it:
   - drink actions
   - serving
   - a Recipe Lab test
   - a successful decorate action (buy, place, move, store, finish, name)
   - any successful Shop purchase (recipe, upgrade, theme, expansion, hire)
2. **The owner is inside their own café's plot box.**

A rush hour shortens Bao's work time at tier 3, but Bao never works for an AFK owner. A player who wanders off
or stands still for 2 minutes gets no help (e2e: away for 130 s, then idle at the counter for 30 s, gives zero
helper drinks).

## Mastery (designed only, not implemented)
`Config/Employees.MasteryPlan = { 0, 25, 75, 175, 400 }` gives five levels from `data.staffWork[id]`. That count
already exists: it counts greetings (Mika), table visits (Theo) and drinks made (Bao), and it shows on each
staff card.

| Level | Work done | Planned perk (small, cosmetic first) |
|---|---|---|
| 1 Trainee | 0 | none |
| 2 Regular | 25 | new idle animation and greeting lines |
| 3 Skilled | 75 | Mika: +0.5 tip on 3★ · Theo: +1 seat tip · Bao: −10% work time |
| 4 Expert | 175 | apron trim colour + badge star |
| 5 Master | 400 | one more Bao recipe (an intermediate one), a name-tag crown, a journal photo |

Design rules for when it's built:
- Perks stay under the player's own earning rate.
- There are no wages, no decay, no losing levels, and no paid boosts.
- Progress comes only from work done while the owner is actively playing (same activity rule as above).
