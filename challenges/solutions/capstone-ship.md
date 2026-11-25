# Capstone part 4 solution: ship it to staging (`capstone_ship`)

Starts from `m14-ship`.

## 1. Publish privately and configure `Ids.local.luau`

1. In Roblox Studio, open your `m14-ship` place and choose **File > Publish to Roblox** as a **Private** experience (never Public while you are testing).
2. In **Game Settings > Security**, turn on **Enable Studio Access to API Services**.
3. Copy `src/shared/Ids.local.example.luau` to `src/shared/Ids.local.luau` (git-ignored) and fill in your staging `UNIVERSE_ID` and `PLACE_ID` (plus `YARD_PLACE_ID` if you also created the second place).
4. Verify no real ids leaked into tracked files:

```bash
node scripts/check-ids.mjs
```

## 2. Run every local check before pushing

```bash
stylua --check .
selene src tests unit
wally install
bash scripts/typecheck.sh
rojo build default.project.json -o build/beacon-yard.rbxlx
rojo build test.project.json -o build/beacon-yard-tests.rbxlx
```

Then run `ServerScriptService.RunGameTests:Invoke()` in Studio Play mode and confirm every non-skipped test prints `TEST PASS`.

## 3. Run the `capstone_ship` check in Studio

Press Play and run `game.ServerScriptService.RunGameTests:Invoke("capstone_ship", "capstone-ship")` in the server command bar.

Expected Output:

- `TEST PASS ship_ids_set`
- `TEST PASS ship_ids_match` (or `TEST SKIP ship_ids_match` while the place is unpublished, because `game.GameId` and `game.PlaceId` are 0)
- `TEST PASS ship_streaming_enabled`
- `TEST PASS ship_localization_table`
- `TEST PASS ship_remotes_six`
- `TEST PASS ship_config_contract`
- `TEST PASS ship_flag_clamp`
- `TEST PASS ship_api_access`

The runner prints a pass code when all seven checks pass. `ship_ids_match` compares `Ids.UNIVERSE_ID` with `game.GameId` and `game.PlaceId` with `Ids.PLACE_ID` (or `Ids.YARD_PLACE_ID`) in a published place, so a copied id from the wrong experience fails there. A skip is not a failure, but a published staging place should show a pass.

## 4. Dry-run and trigger the deploy workflow against your staging place

1. Dry-run locally with no API key:

```bash
node scripts/publish-place.mjs lobby build/beacon-yard.rbxlx --dry-run
```

2. Push your branch to your GitHub fork and wait for every job in `.github/workflows/ci.yml` to pass. There are nine: `commits` (pull requests only), `format`, `lint`, `types`, `ids`, `challenges`, `build`, `milestones` and `actions-pinned`.
3. In your fork's **Settings > Environments**, create the `production` environment. `.github/workflows/deploy.yml` reads that exact name (`environment: production`), so a `staging` environment would never be used. Your staging place is what the secrets point at, not the environment name. Give it two secrets:
   - `ROBLOX_API_KEY`: an Open Cloud key scoped to **Assets API** (`Read` and `Write`) for your staging experience only, with an expiry date.
   - `IDS_LOCAL_LUAU`: the contents of your staging `src/shared/Ids.local.luau`.
4. Open **Actions > deploy > Run workflow**, pick `lobby` (or `both` if you set both place ids), and watch `scripts/publish-place.mjs` PATCH the Assets API and poll `operations/...` until it prints `published version <N> (isPublished true)`.
5. Confirm the new version appears in Creator Hub **Version History** while the experience stays **Private**.
