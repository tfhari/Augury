# Wahapedia 11th edition CSV layout

Checked against the live files on 2026-12-08. Base URL:
`https://wahapedia.ru/wh40k11ed/`. Full field spec (XLSX, Russian and English):
`https://wahapedia.ru/wh40k11ed/Export%20Data%20Specs.xlsx`.

All files are UTF-8, `|`-delimited, with a header row. Every row, header
included, ends with a trailing `|`. Datasheet IDs are zero-padded strings
(`000000614`). Keep them as strings.

## Files the provider needs

| File | Columns | Use |
| --- | --- | --- |
| `Last_update.csv` | `last_update` | Version check. One row, e.g. `2026-12-04 20:51:58`. Re-sync only when it changes. |
| `Datasheets.csv` | `id, name, faction_id, source_id, legend, role, loadout, transport, virtual, is_support, leader_head, leader_footer, damaged_w, damaged_description, link` | Unit names and factions. `damaged_w` / `damaged_description` hold the low-wounds bracket. |
| `Datasheets_models.csv` | `datasheet_id, line, name, M, T, Sv, inv_sv, inv_sv_descr, W, Ld, OC, base_size, base_size_descr` | Model stat lines. One datasheet can have several (e.g. sergeant vs trooper). |
| `Datasheets_wargear.csv` | `datasheet_id, line, line_in_wargear, dice, name, description, range, type, A, BS_WS, S, AP, D` | Weapon profiles. See notes below. |
| `Datasheets_models_cost.csv` | `datasheet_id, line, description, cost` | Points, including repeated-unit tiers. See notes below. |

## Sample IDs (Aeldari, faction `AE`)

| Datasheet | ID |
| --- | --- |
| Wraithknight | 000000614 |
| Wraithknight with Ghostglaive | 000003913 |
| Corsair Voidscarred | 000002532 |

## Notes for parsing

**Weapons (`Datasheets_wargear.csv`)**

- Multi-profile weapons are separate rows named `Weapon - Profile`, e.g.
  `Kombi-rokkit - Busta Rokkit` and `Kombi-rokkit - Shoota`. `line_in_wargear`
  numbers the profiles within one weapon.
- `description` holds the weapon keywords, comma-separated, in mixed case,
  sometimes with a condition: `LETHAL HITS: non-MONSTER/VEHICLE, Rapid Fire 1`,
  `BLAST 1, Torrent`. Split on commas; a `:` separates keyword from condition.
- `BS_WS` is `-` for weapons that don't roll to hit (Torrent). Map to `nil`.
- `type` is `Ranged` or `Melee`.

**Points (`Datasheets_models_cost.csv`)**

Header rows (empty `cost`) set the tier for the rows under them:

```
000000002|1|YOUR 1ST TO 2ND UNITS COST||
000000002|2|1 model|115|
000000002|3|YOUR 3RD+ UNIT COSTS||
```

This is how repeated units cost more, and it's what list validity will need.
