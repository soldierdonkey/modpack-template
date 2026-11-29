# core

The core mod (`__PACK_ID__`) and the starter datapack `datapacks/__PACK_ID___core`. Shared code that the other __PACK_NAME__ mods build on goes in the mod; data and tuning it reads go in the datapack. It also hosts run-pack's single-player command listener.

## Files

- `mod-src/__PACK_ID__/`: the mod (Java, Gradle, own README/CHANGELOG). Scaffolded from [mod-template](mod-template.md).
- `mod-src/__PACK_ID__/src/main/java/__GROUP_PATH__/__PACK_ID__/__PACK_CLASS__.java`: `@Mod` entry point. On the client, registers `DevRcon`'s server start/stop listeners.
- `mod-src/__PACK_ID__/src/main/java/__GROUP_PATH__/__PACK_ID__/remote/`: run-pack's command listener (`DevRcon`, `RconListener`). See [run-pack](run-pack.md#on-demand-commands).
- `mods/__PACK_ID__-1.0.0.jar`: built jar (tracked; `repo` in `mods.json`).
- `datapacks/__PACK_ID___core/`: starter datapack (`pack.mcmeta`, `pack.properties`, `README.md`, `CHANGELOG.md`, `data/__PACK_ID__/`).

## How it works

Forge loads the mod from `mods/`. The constructor logs `__PACK_ID__ loaded`. On a client it also registers the dev command listener, which stays off unless run-pack set `__PACK_UPPER___RCON` ([run-pack](run-pack.md)).

[packfinder](packfinder.md) loads `datapacks/__PACK_ID___core` into every world. New IDs go in the `__PACK_ID__` namespace (`data/__PACK_ID__/...`). Overrides of another mod's files use that mod's namespace and path ([data-map](../data-map.md)).

When the core mod grows, list each package here and give each separate behaviour its own feature doc.

## Config / tunables

None yet.

## Changes

- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

- The command listener uses client-only classes. Keep its registration inside the `Dist.CLIENT` check, or a dedicated server crashes on load.
- Build with JDK 17 or 21 (`cd mod-src/__PACK_ID__ && ./gradlew build`). The build copies the jar into `mods/`.
