# packfinder-exclude

Let an order file name packs that packfinder must leave alone. Some mods write a pack into `resourcepacks/` at every launch (in Soulrend: Quark's `Quark Programmer Art.zip`, Furnish's `Furnish Door Knock Silencer.zip`). They are meant as optional packs, but packfinder force-loads everything in the folder, so every player gets them. Soulrend's `general-restructure-to-template` plan needs this before its Paxi move (decision "Mod-written packs").

- **Feature:** `packfinder` ([doc](../features/packfinder.md))
- **Added:** 2026-12-11
- **Progress:** 4/6 (keep in sync with the row in [../TODO.md](../TODO.md))

## Decisions

Settled on 2026-12-11. Change them here if the plan changes.

| Topic | Decision |
| --- | --- |
| Syntax | A new optional key `exclude` next to `loadOrder` in both order files: file or folder names in the folder. 1.1 files keep working |
| Effect | packfinder doesn't create a pack for an excluded file. In `resourcepacks/`, vanilla's own pack list still offers it as an optional pack (off unless a player turns it on), as without packfinder. In `datapacks/` nothing else reads the folder, so an excluded datapack doesn't load at all |
| Warnings | An excluded name that is also in `loadOrder` warns and stays excluded. An excluded name with no file is silent: mod-written packs don't exist before the first launch |
| Parsing | Order-file parsing moves into a pure class (`OrderFile`), unit-tested with the existing JUnit setup |
| Version | 1.2.0 |

Example:

```json
{
  "loadOrder": ["my_pack", "@fabric", "my_other_pack"],
  "exclude": ["Quark Programmer Art.zip", "Furnish Door Knock Silencer.zip"]
}
```

## Steps

- [x] Implement: `OrderFile` (reads `loadOrder` and `exclude`), `FolderPacks` skips excluded files during discovery and warns about excluded names in `loadOrder`
- [x] Unit tests for `OrderFile`: no `exclude` key, both keys, an excluded name in `loadOrder`, a malformed file
- [x] Build 1.2.0; update the submodule's `README.md` (Configuration) and `CHANGELOG.md`
- [x] Game test in a real instance: an excluded resource pack is missing from `Reloading ResourceManager:` but offered by vanilla as `file/<name>`, an excluded datapack is missing from `/datapack list`, and anchors still work. Rule 7 headless test
- [ ] Commit in `mod-src/packfinder`; here, replace the jar with `mods/packfinder-1.2.0.jar`, update `mods.json`, `docs/features/packfinder.md`, `docs/feature-map.md`, `TEMPLATE.md`, then `./update-pointers.sh --push packfinder`
- [ ] Release to CurseForge with `./publish.sh packfinder`, then close this todo

## Files

- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/OrderFile.java`
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/FolderPacks.java`
- `mod-src/packfinder/src/test/java/io/github/soldierdonkey2/packfinder/OrderFileTest.java`
- `mod-src/packfinder/gradle.properties`
- `mod-src/packfinder/README.md`
- `mod-src/packfinder/CHANGELOG.md`
- `mods/packfinder-1.2.0.jar`
- `mods.json`
- `docs/features/packfinder.md`
- `docs/feature-map.md`
- `TEMPLATE.md`

## Notes

Decisions, open questions, dead ends. Newest at the bottom, dated.

- 2026-12-11: Considered an exclude list, disabling the mods' pack generation in their configs, and accepting the packs. Soulrend chose the list: Furnish has no setting, and excluded resource packs fall back to vanilla's optional list, so players keep the choice they have without packfinder.
- 2026-12-11: Steps 1-4 done (packfinder commit c891766). Game test in the Soulrend instance with Paxi taken out (its mixin skips packfinder's ordering): the log line named the three skipped resource packs, all three were still available as `file/` packs, `pf_test_excluded` was neither enabled nor available, and anchors still placed packs below `lithostitched/breaks_seed_parity` and `fabric`. Joined in 59 s.
