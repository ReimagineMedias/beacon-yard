# Monetization audit (m16)

The store was checked against this list at `m16-design-pass`. Each line says what the game does and where. A line that becomes false is a design bug, not a tuning choice. `unit/specs/MonetizationAudit.spec.luau` checks the copy rules automatically.

| Check | Status | Where |
|---|---|---|
| Everything the shop sells for Robux is also reachable with coins or play | Yes: the Coin Pack only adds coins players also earn; the Speed Pass is a small speed bonus on top of the coin-bought Speed | `ShopService`, `PassService` |
| No paid random items | None exist; `PolicyProbe` already reads `ArePaidRandomItemsRestricted` | `PolicyProbe` |
| Prices are shown before the purchase prompt, in coins or Robux | Yes, on every button | `ShopLabels` |
| No pressure words ("now", "hurry", "last chance", "only", "limited", "!") or countdowns | Yes for every shop label and offer line | `OfferRules.PRESSURE_WORDS`, audit spec |
| Declining is as easy as buying | Offer prompt: Buy and No thanks are the same size; gamepad focus starts on No thanks | `OfferPrompt` |
| Offers appear only at a moment of real need, never mid-drill | After a drill the player barely survived or lost; never while Active | `OfferRules.decide`, `DrillDirector` |
| Offer frequency is capped | At most 2 a visit, one per 10 minutes, none right after a purchase | `OfferRules` |
| Coins before Robux | A player who can afford a Shield is offered a Shield for coins | `OfferRules.decide` |
| New players are not offered Robux | Only after 3 drills | `OfferRules.MIN_DRILLS_FOR_ROBUX` |
| Every offer shown is measured | `offer_shown_<kind>` custom events, next to the shop's economy sinks | `OfferService` |
| Receipts are idempotent | The purchase id is saved with the coins | `ReceiptRules`, `MonetizationService` |

Changes made in this pass: the contextual post-drill offer (`OfferService`, `OfferPrompt`), the frequency caps, coin-first offers, the Robux gate for new players, and the copy check. Regional pricing for developer products and passes is a Creator Hub setting, not code; it is on the launch checklist rather than here.
