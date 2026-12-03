# Monetization (disabled)

`FeatureFlags.Monetization = false`. `PurchaseService` registers `ProcessReceipt` only when enabled.
Products table is **empty** — no IDs were invented.

Principles: fixed-price cosmetics only; no loot boxes, random rewards, timers, streak punishment,
pay-to-win or purchase-gated progression.

To enable (after owner approval of product list & prices):
1. Create Developer Products in the Creator Dashboard.
2. Add `[productId] = { cosmetic = "<id>" }` in `PurchaseService.luau` and the cosmetic content.
3. Flip the flag; test in Studio with test purchases; confirm receipts are idempotent (receipt ID stored before granting, rollback on failed save).
