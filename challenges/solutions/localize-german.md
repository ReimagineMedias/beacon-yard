# Localisation, level 2: add German

Starts from `m14-ship`.

The check is `challenges/localize-german.luau`. Run it from either command bar during Play, after rebuilding the place file:

```lua
require(game.ReplicatedStorage.GameTests.challenges["localize-german"]).run(nil)
```

Adding a language is a new column. Nothing in the code changes. In `src/locale/Strings.csv`, add `de` to the header and a German text to every row, in the same order as the other columns:

```csv
Key,Source,Context,Example,en,fr,es,de
shop.close,Close,Button that closes the shop.,,Close,Fermer,Cerrar,Schließen
shop.price,{n} coins,A price in coins. {n} is a whole number.,5 coins,{n} coins,{n} pièces,{n} monedas,{n} Münzen
```

Do all fifteen rows. Three things to look out for:

1. **Placeholders.** `{n}`, `{price}`, `{short}`, `{detail}` and `{bonus}` must appear in the German text, spelled exactly as in the English. `FormatByKey` throws when an argument has nowhere to go, and `Localize.t` would then quietly show English for that sentence. The test lists every row that lost one.
2. **Commas in a value.** A text that contains a comma, such as `{price}, need {short} more`, goes in double quotes, or the CSV splits it into two columns.
3. **Word order.** German often puts the verb elsewhere, so translate the sentence rather than the words. That is why the strings hold whole sentences with placeholders, and not pieces the code glues together.

The column header is `de`, the language code, not `de-de`. The Translator for a player whose Roblox language is German picks the `de` column.

After a rebuild, `localization_table` in the main suite still passes, because it only checks that the CSV and the English templates agree. It would catch a new key you added to one and forgot in the other.
