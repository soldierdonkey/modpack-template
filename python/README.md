# python/

Helper and generator scripts, one folder per area (`python/<area>/`). Run them from the instance root. Each script belongs to a feature: list it in that feature doc's **Files** section and in [../docs/feature-map.md](../docs/feature-map.md).

- `instance/`: writes `minecraftinstance.json` for a fresh clone ([instance-file](../docs/features/instance-file.md)).
- `publish/`: the shared Gradle project `publish.sh` uses to zip and upload in-house packs ([mod-publishing](../docs/features/mod-publishing.md)).
