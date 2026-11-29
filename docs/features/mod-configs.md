# mod-configs

Settings for third-party mods.

## Files

- `config/`: mod settings
- `defaultconfigs/`: server config defaults copied into new worlds
- `config/packfinder/`: pack load order ([packfinder](packfinder.md))

## How it works

Each mod reads its own files from `config/`.

Only settings are tracked. Files that mods write out themselves (docs, examples, translations, themes, editor and session state) are ignored in [.gitignore](../../.gitignore) under `Config: written by mods`, and the mods recreate what they need on launch. When a mod is removed, delete its config in the same commit.

## Config / tunables

One row per setting changed from the mod's default.

| Key | File | Default | Effect |
| --- | --- | --- | --- |

## Changes

- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

None known.
