# Incident runbook (m17)

What to do when something breaks in the live game. Practise it with `lune run scripts/lune/incident-drill` before you need it; the drill prints every command with `--dry-run`.

## Severity

`IncidentOps.classifySeverity` is the rule; the table is the same rule in words.

| Severity | When | First move |
|---|---|---|
| SEV-1 | Data corruption, players cannot join, or an economy exploit | Kill switch now, then wake whoever owns the system |
| SEV-2 | Purchases broken, or a crash rate of 5% or more | Kill switch for the broken feature, fix within the hour |
| SEV-3 | A feature degraded, or a crash rate of 1% or more | Fix in the next deploy |
| SEV-4 | Anything smaller | Ticket |

## Kill switches

Every switch is an Experience Config that defaults to on. Only the boolean `false` turns it off (`LiveFlags`), so a typo or a ConfigService outage never closes a feature by accident. Servers pick a change up within about a minute and in one config read.

| Key | Stops | A player who tries it sees |
|---|---|---|
| `shop_enabled` | Coin purchases and purchase prompts in the shop (receipts already paid still arrive) | "Shop is paused for maintenance" |
| `upgrades_enabled` | Upgrade tiers and the Rebuild | "Upgrades are paused for a moment" |
| `quests_enabled` | Quest claims (progress keeps counting) | "Quest rewards are paused for a moment" |
| `offers_enabled` | Post-drill offers | Nothing: no offer appears |
| `coop_enabled` | The two-player beacon repair | "The beacon repair is paused for a moment" |
| `exchange_enabled` | Listing and buying on the exchange (claimed purchases still finish) | "The exchange is paused for a moment" |
| `season_s01_enabled` | Season 1: every beat and the tier track | Nothing: no banner, no season XP |
| `season_s02_enabled` | Season 2: the beats whose `season` is `s02` | Nothing: no banner for those beats |
| `metrics_enabled` | Writes of the launch metrics feed | Nothing |

The messages are toasts with the deny sound, from `LiveFlags.pausedMessage`. A request from the client stops at RemoteGuard, which sends the same toast, so a paused feature never fails silently.

```sh
node scripts/set-config.mjs shop_enabled=false --message "SEV-2: shop closed" --dry-run
```

Drop `--dry-run` to send it (it needs `ROBLOX_API_KEY` with config write access and the universe id).

## Recovery order

`IncidentOps.validateRecoveryPlan` checks this order; the drill fails if you change it.

1. **kill_switch**: stop the damage.
2. **rollback_or_fix**: fix the data file or code (or publish the last good version), check it (`lune run scripts/lune/check-data`, the specs), publish.
3. **scope_affected**: find who was hit before you repair anything (see "Restore player data" below).
4. **delayed_restart**: Creator Dashboard, Configurations, Server management, Restart Servers, with "Restart only servers with outdated versions" and a delay so players can leave on their own. The game warns them: `RestartNotice` toasts "Server restarting for an update in N min" from `ServerRestartScheduled`, again at one minute left, and for anyone who joins meanwhile.
5. **kick_affected**: every affected player is out of session. A drained server version is not enough: the session lock belongs to the player, so a player who rejoins a new server holds the profile again and saves over any repair.
6. **merge_restore**: repair the data, by one of the two routes below.
7. **postmortem**: switch the feature back on, then write it up.

Never restart first, and never write to a profile that a server still has open.

## Restore player data

1. **Scope the affected players.** Take the user ids from the Shield sink events (Creator Dashboard, Analytics, Economy events, filter the Shield SKU; the CSV export lists them) or from the server purchase log. Every player who bought the item while it was wrong, including players whose balance is still only in a server's memory, is on the list. Work out each player's repair in coins (the price they should have paid, minus what they paid).
2. **Then, for each player, one of:**
   - **Kick and restore.** Kick the player with a message ("We are fixing your coins. Please rejoin in a few minutes."), wait until they are out of session, restore the profile, and let them back in. Use this when the player is online and the fix must land now.
   - **Write a profile patch.** The patch is stored apart from the profile and `DataService` applies it when the player's profile next loads, after `Reconcile`. It is safe whether or not the player is online. Use this for everyone who is offline and as the default.

   ```sh
   node scripts/write-profile-patch.mjs <universeId> <userId> shield-4coin-<userId> -36 "Shield sold at 4 coins" --dry-run
   ```

   Drop `--dry-run` and add `--send` to store it (it needs `ROBLOX_API_KEY` with the data store read, create and update scopes). The patch id must be unique per repair; storing the same id twice does nothing, and a profile that already applied an id skips it. A negative amount never takes a balance below 0 and takes earned coins before bought ones. The load logs `profile_patch_applied` (value: the coin change, field: your reason), so count the applied patches against your list.
3. **Never write a profile a server holds**, with any tool. The write looks fine until that server's next save overwrites it.

## Post-mortem

Blameless: describe what the system allowed, not who typed what. Timeline in UTC, impact in numbers (players, coins, Robux, minutes), what caught it (an alert, a report, the dashboard), the cause, and action items with an owner and a date. Check the launch dashboard (`lune run scripts/lune/launch-dashboard`) for the minutes around the incident.
