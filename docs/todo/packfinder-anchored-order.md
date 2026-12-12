# packfinder-anchored-order

Let packfinder's order files place its packs among packs it doesn't own (built-in, `mod:*`, world, server and generated packs), instead of always above all of them. Today `PackRepositoryMixin` moves every packfinder pack to the top of the selection, so a pack can't sit below a mod's or a generated pack. Packs moving from Paxi need this to keep their exact priority (Soulrend's `general-restructure-to-template` plan, decision "Pack order"), and any pack moving from another loader hits the same gap.

- **Feature:** `packfinder` ([doc](../features/packfinder.md))
- **Added:** 2026-12-11
- **Progress:** 4/6 (keep in sync with the row in [../TODO.md](../TODO.md))

## Decisions

Settled on 2026-12-11. Change them here if the plan changes.

| Topic | Decision |
| --- | --- |
| Syntax | An entry starting with `@` in `loadOrder` is an anchor: `@<pack id>` names a selected pack packfinder doesn't own. Other entries stay file or folder names. No new keys, so 1.0 files keep working |
| Placement | The file still reads lowest priority first. Own packs listed before an anchor load directly below that anchor, in listed order. Own packs after the last anchor, and every unlisted pack, go to the top as in 1.0 (unlisted alphabetically, below the listed top packs). A file without anchors behaves exactly like 1.0 |
| Pack IDs | Anchors match `Pack.getId()`: what `/datapack list` prints, without the `(built-in)` or `(world)` suffix, e.g. `@mod:sdrp`, `@lithostitched/breaks_seed_parity`, `@vanilla`. Resource pack IDs aren't shown in game, so a missing anchor's warning lists the selected IDs |
| Missing anchor | An anchor that isn't selected (mod removed, pack renamed) warns once, listing the selected IDs, and its packs join the next anchor's group (the top group after the last anchor). Packs never disappear because of an anchor |
| Anchor on an own pack | `@` naming one of packfinder's own packs is ignored with a warning; own packs are ordered by listing them |
| Version | 1.1.0 (new, backward-compatible feature) |
| Tests | The placement logic is a pure function over pack IDs, unit-tested with JUnit 5 (`./gradlew test`); a game test checks real datapack and resource pack IDs |

Example, for datapacks between built-in packs:

```json
{ "loadOrder": [
  "intstrong_endrem",
  "@lithostitched/breaks_seed_parity",
  "my_rebalance",
  "my_tweaks"
] }
```

`intstrong_endrem` loads directly below `lithostitched/breaks_seed_parity`; `my_rebalance` and `my_tweaks` go to the top.

## Steps

- [x] Implement: split the ordering out of `FolderPacks` into a pure placement class, parse `@` entries into groups, apply them in `FolderPacks.reorder`, with the warnings above
- [x] Unit tests: no anchors (1.0 order), anchors between foreign packs, missing anchor, anchor on an own pack, unlisted packs, anchor that is the bottom-most pack (`@vanilla`)
- [x] Build 1.1.0; update the submodule's `README.md` (Configuration) and `CHANGELOG.md`
- [x] Game test in a real instance: a datapack anchored below a built-in pack and one above, a missing anchor, and a resource pack anchored below a mod's pack; check `/datapack list enabled` and the `Reloading ResourceManager:` line. Rule 7 headless test
- [ ] Commit in `mod-src/packfinder`; here, replace `mods/packfinder-1.0.0.jar` with `packfinder-1.1.0.jar`, update `mods.json` (by hand: `--generate` needs a `minecraftinstance.json`, which the template has none of), `docs/features/packfinder.md`, `docs/feature-map.md` and `TEMPLATE.md`, then `./update-pointers.sh --push packfinder` (pushes the mod repo: ask first)
- [ ] Release to CurseForge with `./publish.sh packfinder` (needs the owner's `CURSEFORGE_TOKEN`), then close this todo

## Files

- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/FolderPacks.java`
- `mod-src/packfinder/src/main/java/io/github/soldierdonkey2/packfinder/Placement.java`
- `mod-src/packfinder/src/test/java/io/github/soldierdonkey2/packfinder/PlacementTest.java`
- `mod-src/packfinder/build.gradle`
- `mod-src/packfinder/gradle.properties`
- `mod-src/packfinder/README.md`
- `mod-src/packfinder/CHANGELOG.md`
- `mods/packfinder-1.1.0.jar`
- `mods.json`
- `docs/features/packfinder.md`
- `CHANGELOG.md`

## Notes

Decisions, open questions, dead ends. Newest at the bottom, dated.

- 2026-12-11: Needed by Soulrend's restructure. Its baseline has 10 Paxi datapacks sorted among the built-in packs (e.g. `intstrong_endrem-1.0.0-1.18.2-1.19.2` between `generated/fragmentum_layer` and `lithostitched/breaks_seed_parity`) and 4 resource packs above all Paxi packs (`Moonlight Mods Dynamic Assets`, `Nightfall Enhance-1.1.6-all.jar:packs/efn_enhance_must`, `fabric`, `generated/fragmentum_layer`). "Below the next anchor" was chosen over "above the previous anchor" because it keeps a file without anchors meaning exactly what it meant in 1.0 (everything on top).
- 2026-12-11: Steps 1-4 done (packfinder commit 6f65a14, not pushed). The game test ran in the Soulrend instance, because the template has no game install. Paxi had to be taken out for it: Paxi's `MixinPackRepositoryForge` injects into `rebuildSelected` at HEAD and cancels, so packfinder's RETURN injector never runs while Paxi is installed (1.0 had the same limitation; documented as a gotcha). The first run also warned about anchors that do exist, because vanilla rebuilds partial selections while a world loads, so a missing anchor now warns only when no available pack has that ID. `CHANGELOG.md` here is the generated pack's own changelog, so it gets no line. Resource pack IDs seen in Soulrend: `Moonlight Mods Dynamic Assets`, `efn_enhance_must` (the `Reloading ResourceManager:` line shows `Nightfall Enhance-1.1.6-all.jar:packs/efn_enhance_must` for it), `fabric`, `generated/fragmentum_layer`.
