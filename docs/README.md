# Contributor docs

Backend/feature docs for contributors and agents. Not a player guide. Rules: [AGENTS.md](../AGENTS.md). New docs start from [_template.md](_template.md).

- **[feature-map.md](feature-map.md):** every custom file and folder in the repo, grouped by feature. Start here to find where something lives.
- **[data-map.md](data-map.md):** what each datapack and data folder does and its format (overrides vs new content).
- **`features/<feature-name>.md`:** one deep-dive doc per feature.
- **`audits/`:** research notes and analyses that are not tied to one feature's doc.
- **[TODO.md](TODO.md):** open multi-step work, with date added and progress. Each todo's plan lives in `todo/`; workflow in [todo/README.md](todo/README.md).

## Feature index

One row per feature. Name = doc filename = CHANGELOG/commit prefix. Paths and details are in [feature-map.md](feature-map.md).

| Feature | Doc | Main path |
| --- | --- | --- |
| core | [features/core.md](features/core.md) | `mod-src/__PACK_ID__/`, `datapacks/__PACK_ID___core/` |
| mod-template | [features/mod-template.md](features/mod-template.md) | `mod-src/_template/` |
| packfinder | [features/packfinder.md](features/packfinder.md) | `mod-src/packfinder/`, `config/packfinder/` |
| mod-publishing | [features/mod-publishing.md](features/mod-publishing.md) | `publish.sh`, `tools/scripts/publish/`, `*/pack.properties` |
| submodules | [features/submodules.md](features/submodules.md) | `.gitmodules`, `update-pointers.sh` |
| fetch | [features/fetch.md](features/fetch.md) | `fetch.sh`, `mods.json`, `tools/fetch/` |
| instance-file | [features/instance-file.md](features/instance-file.md) | `generate-instance.sh`, `tools/generate_instance/` |
| run-pack | [features/run-pack.md](features/run-pack.md) | `run-pack.sh`, `tools/run_pack/`, `mod-src/__PACK_ID__/.../remote/` |
| resource-packs | [features/resource-packs.md](features/resource-packs.md) | `resourcepacks/` |
| mod-configs | [features/mod-configs.md](features/mod-configs.md) | `config/` |
| agent-commands | [features/agent-commands.md](features/agent-commands.md) | `.claude/commands/`, `.claude/skills/` |

Rows marked _todo_ have no feature doc yet. Write the doc the next time you touch that feature, and replace _todo_ with a link.
