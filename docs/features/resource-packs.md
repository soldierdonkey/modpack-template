# resource-packs

Third-party resource packs shipped with the instance, and the in-house pack `resourcepacks/__PACK_ID___assets`. [packfinder](packfinder.md) keeps every pack in `resourcepacks/` enabled.

## Files

- `resourcepacks/`: the packs
- `resourcepacks/__PACK_ID___assets/`: in-house assets that tools write (models, textures, lang). Other features own its subfolders; see [feature-map.md](../feature-map.md).
- `config/packfinder/resourcepack_order.json`: priority order, lowest first
- `.gitattributes`: line ending rules; no files use Git LFS

## How it works

Third-party zips are not tracked in git: [fetch](fetch.md) lists them in `mods.json` and downloads them. `__PACK_ID___assets/` is tracked.

## Config / tunables

None. Priority is set in the order file (see [packfinder](packfinder.md)).

## Changes

- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

- A player's `options.txt` (untracked) may still name a removed pack.
- After adding, updating or removing a pack, run `./fetch.sh --generate`.
- A new pack is enabled as soon as it is in the folder. Add it to the order file if its priority matters.
- Check a pack's license on each site before setting it to `repo` in `mods.json`.
