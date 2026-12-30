# run-pack

Launches the __PACK_NAME__ instance from the shell in offline mode, without the CurseForge app, and runs commands in its single-player world from the terminal. AGENTS.md rule 7 uses it for headless smoke tests. The client reuses the Forge install, libraries, assets and Java runtime that CurseForge already downloaded. Ported from the Soulrend development instance via Winterheart.

## Files

- `run-pack.sh`: entry point. A wrapper that builds `tools/run_pack` (`cargo build --release`, a no-op when up to date) and `exec`s `tools/run_pack/target/release/run-pack` with `RUN_PACK_GAME_DIR` set to the instance root. `./run-pack.sh --help` lists the options.
- `tools/run_pack/Cargo.toml`: the Rust crate (binary `run-pack`; deps `serde_json`, `regex`, `md-5`, `ctrlc`, `getrandom`, and `libc` on Unix).
- `tools/run_pack/src/main.rs`: parses options, picks Java, refuses to start if the instance is already running, then `exec`s the game (on Windows: runs it as a child and passes on its exit code). With `--headless` it runs the game in the background and watches it instead.
- `tools/run_pack/src/launch.rs`: reads the version JSONs and builds the client's java argument list, and rewrites the log4j config.
- `tools/run_pack/src/platform.rs`: everything that differs between macOS and Windows (OS name and separators, Java path, process handling, hiding the window).
- `tools/run_pack/src/rcon.rs`: RCON client behind `--send`, `--console`, `--run` and the headless stop.
- `tools/run_pack/.gitignore`: ignores `target/`.
- `mod-src/__PACK_ID__/src/main/java/__GROUP_PATH__/__PACK_ID__/remote/DevRcon.java`: the in-game side, in [core](core.md). Reads `__PACK_UPPER___RCON`, starts/stops the listener with the integrated server, runs each command and captures its output.
- `mod-src/__PACK_ID__/src/main/java/__GROUP_PATH__/__PACK_ID__/remote/RconListener.java`: RCON protocol server on 127.0.0.1 (auth, exec, 4096-byte reply packets).
- `mod-src/__PACK_ID__/src/main/java/__GROUP_PATH__/__PACK_ID__/__PACK_CLASS__.java`: registers `DevRcon`'s server start/stop listeners (client only).
- `local/run-pack/log4j.xml`: gitignored. Generated on each launch, see [Console logs](#console-logs).
- `local/run-pack/rcon-password`: gitignored. The listener password, generated on the first launch.

## How it works

```sh
./run-pack.sh                      # offline player "Developer"
./run-pack.sh --username Tester    # different offline name
./run-pack.sh --dry-run            # print the java command, don't launch
./run-pack.sh --world "Smoke Test" # join a single-player world on start

./run-pack.sh --headless --world "Smoke Test"          # smoke test (rule 7): load the world, then stop
./run-pack.sh --headless --until 'Sound engine started' --timeout 300   # mods + resources loaded, no world
./run-pack.sh --headless --world "Smoke Test" --keep-running   # leave it running, hidden
./run-pack.sh --headless --world "Smoke Test" --run "time set day" --run "gamerule doDaylightCycle false"

./run-pack.sh --send "give Developer minecraft:diamond 3"   # command in the running world, prints the output
./run-pack.sh --console                              # interactive prompt; Ctrl-D quits
./run-pack.sh --send quit                            # close the game
```

1. `launch.rs` reads `baseModLoader.name` (`forge-__FORGE_VERSION__`), `allocatedMemory` and `javaArgsOverride` from `minecraftinstance.json`.
2. It loads `<install>/versions/forge-__FORGE_VERSION__/forge-__FORGE_VERSION__.json` and the vanilla JSON it `inheritsFrom` (`1.20.1`). It applies the current OS's library and argument rules and merges the libraries. A Forge entry replaces a vanilla one with the same `group:artifact:classifier`.
3. The classpath is the library jars plus the Forge version jar. Natives come from `<install>/natives/forge-__FORGE_VERSION__`, which CurseForge already extracted. Assets come from `<install>/assets`.
4. Offline login: `--userType legacy` and access token `0`. The UUID is UUIDv3 of `OfflinePlayer:<name>`, the same one a vanilla offline server assigns.
5. On top of the version-JSON arguments, it adds the extra JVM flags CurseForge passes: `-Xms256m`, `-Dfml.ignorePatchDiscrepancies=true`, `-Dfml.ignoreInvalidMinecraftCertificates=true`, `-Duser.language=en`.

The game directory is the repo root, so a run uses the same `mods/`, `config/`, `saves/` and `options.txt` as a CurseForge launch.

### Console logs

Mojang's log config (`<install>/assets/log_configs/client-1.12.xml`) prints each console event as XML (`LegacyXMLLayout`) for its own launcher. `launch.rs` writes a copy to `local/run-pack/log4j.xml` with that layout replaced by a text `PatternLayout` (`CONSOLE_LAYOUT`), and passes the copy as `-Dlog4j.configurationFile`. Lines look like `HH:mm:ss [thread/LEVEL] [logger]: message`.

- Colors: time blue, logger cyan, level tag by level (INFO green, WARN yellow, ERROR red, FATAL white on red). WARN, ERROR and FATAL messages and stack traces are colored too.
- `noConsoleNoAnsi` drops the colors unless stdin and stdout are both a terminal, so `logs/run-pack-headless.out` and piped output are plain text.
- The file appender is unchanged, so `logs/latest.log` and `--until` behave as before.
- If the config has no XML layout or the copy can't be written, run-pack warns and passes Mojang's config.

### Headless mode

`--headless` means a hidden client. The macOS client can't run without a window, so the game runs normally with its app hidden. On Windows the window stays visible.

1. The game runs in the background with stdin from `/dev/null`. Its stdout/stderr go to `logs/run-pack-headless.out`. The readable log is still `logs/latest.log`.
2. On macOS, once a second, run-pack hides the app with `NSRunningApplication.hide` through `osascript -l JavaScript`. That needs no Accessibility permission.
3. If there's a pattern (`--until REGEX`, or `<username> joined the game` when `--world` is given), run-pack waits for it in `logs/latest.log`. It ignores the file until its first line (start time and launch arguments) differs from the previous run's, so the old log can't match.
4. To stop the game, run-pack first sends `quit` to the command listener (below), which closes the game through `Minecraft.stop()`, the window close button's path, and waits up to 60 s. If no world is loaded (no listener) or that fails, it sends `SIGTERM`, and the shutdown hook saves the world. If the game is still running after another 60 s, run-pack sends `SIGKILL`. Windows has no `SIGTERM`, so there it is killed right away. Ctrl-C does the same.
5. At the end, it prints how many `/ERROR]` lines `logs/latest.log` has, plus the newest file in `crash-reports/` if a new one appeared.

| Outcome | Exit code | Game |
| --- | --- | --- |
| Pattern seen | 0 | Stopped (left running with `--keep-running`) |
| Timed out | 124 | Stopped |
| Game exited before the pattern | 1 | — |
| No pattern, game exited cleanly | 0 | — |
| Ctrl-C | 130 | Stopped |
| `--run` command failed (no world, connection, password) | 1 | Stopped, or left running with `--keep-running` |

For rule 7, look at `logs/latest.log`: the __PACK_NAME__ mods log under their own names.

### On-demand commands

Ported from Soulrend's client listener (`soulrend_dev_utils`). It lives in the core mod, so there is no extra jar to leave out of the export.

1. Every launch generates `local/run-pack/rcon-password` once (mode 600; on Windows it inherits the folder's permissions) and starts java with env `__PACK_UPPER___RCON=__RCON_PORT__:<password>`. CurseForge launches don't set it, so they open no port.
2. On `ServerStartedEvent` (the integrated server, which exists only while a world is loaded), `DevRcon` reads the variable and `RconListener` binds `127.0.0.1:__RCON_PORT__`. It is explicitly IPv4: the loopback address is `::1` on macOS. It serves the Source RCON protocol on daemon threads. A wrong password is logged and answered with id -1. On `ServerStoppingEvent` it closes.
3. A command whose first word is a client command root (`ClientCommandHandler`) runs on the client thread. Anything else runs on the integrated server thread through `Commands.performPrefixedCommand` with permission 4, so it works with cheats off. The RCON thread waits up to 30 s for the result.
4. Every output message goes into the reply and is logged as `[Dev RCON] <line>`. Messages sent after the reply (async work) only reach the log.
5. `quit` (unless a client command has that root) replies `Closing the game`, then calls `Minecraft.stop()` on the client thread after 300 ms.

From the shell:

- `--send CMD` (repeatable) prints `> /CMD`, then the reply. A leading `/` is optional. It exits 1 if nothing is listening or the password is wrong.
- `--console` opens a prompt (no line editing). Ctrl-D quits.
- `--run CMD` (repeatable, on launch) waits for the ready pattern and the port, then sends the commands. In headless mode this happens before the game is stopped or left running. In the foreground a helper thread sends them, and the game is a child of run-pack rather than `exec`ed.

Replies come in 4096-byte packets, and one shorter than 4096 bytes ends the reply. The client sends no end-marker packet, because vanilla RCON drops the connection when two packets arrive together. The listener sends an empty packet after a reply that is an exact multiple of 4096 bytes.

## Config / tunables

| Key | File | Default | Effect |
| --- | --- | --- | --- |
| `MC_INSTALL` | env | `../../Install` from the instance if it exists, else `~/Documents/curseforge/minecraft/Install` (Windows: `%USERPROFILE%\curseforge\minecraft\Install`) | CurseForge install dir |
| `FORGE_VERSION` | env | `baseModLoader.name` in `minecraftinstance.json` | Version JSON to launch |
| `JAVA` | env | `<install>/java/java-runtime-gamma/Contents/Home/bin/java` (Java 17; Windows: `bin/java.exe` or `windows-x64/java-runtime-gamma/bin/java.exe` in that folder), else `java` on PATH | Java binary |
| `MEMORY_MB` | env | `allocatedMemory` in `minecraftinstance.json`, else 7040 | `-Xmx` |
| `--username` | arg | `Developer` | Offline player name |
| `--world` | arg | none | `--quickPlaySingleplayer <name>` (a folder in `saves/`), which also sets the default `--until` |
| `--until` / `--timeout` / `--keep-running` | arg | `<username> joined the game` / 600 s / off | Headless wait and stop behaviour |
| `--run` / `--send` / `--console` | arg | — | See [On-demand commands](#on-demand-commands) |
| `RCON_PORT` | `tools/run_pack/src/main.rs` | __RCON_PORT__ | Listener port, unique per instance so several can run at once (Soulrend 25576, Winterheart 25577) |

## Changes

- 2026-12-29 (template): ported to Windows, with the window visible in headless mode. Platform code moved to `platform.rs`; a new `latest.log` is recognised by its first line instead of its inode; the install dir is looked up next to `Instances/` first. Tested on macOS in a generated pack without mods (Forge 47.4.28): launch arguments unchanged, two headless runs in a row with `--until 'Sound engine started'` passed (15 s and 13 s, 0 ERROR lines). Not tested: joining a world, `--run`, foreground launches, and anything on Windows beyond type-checking.
- __DATE__: Created from the modpack template. Not yet tested in this instance.

## Gotchas

- Some mods treat offline names on their supporter lists specially (Citadel draws a follower model). If the pack has such a mod, check a new default name against its list.
- **The display must be awake.** If the Mac's display is asleep, the client fails at `Failed to find a primary monitor - this means LWJGL isn't working properly`. Forge then waits on an error dialog until the timeout (exit 124). Wake the screen and run it again.
- The first run after a change in `tools/run_pack/` rebuilds it, which needs `cargo` on PATH.
- Agents running it from a sandboxed shell need the sandbox disabled for this command, because GLFW needs the window server.
- Stopping a headless client without a world loaded falls back to SIGTERM, which can segfault in GLFW teardown and make macOS show "Java quit unexpectedly". The world is saved before that. To end a run early, signal the **script** (`kill -INT <pid>`), not java, so it can send `quit` first. To close a game left running, use `./run-pack.sh --send quit`.
- The listener runs any command at permission 4 for whoever has the password in `local/run-pack/rcon-password`. It binds 127.0.0.1 only.
- Forge's client command dispatcher is null until the client has received the server's commands, shortly after joining. `DevRcon` treats that as "no client commands", so early `--run` commands and `quit` go to the server path instead of throwing a `NullPointerException`.
- `--world` names a folder in `saves/`. Use a throwaway copy (e.g. `saves/Smoke Test`): joining a world writes chunks and player data to it.
- **Windows is untested.** The code type-checks for `x86_64-pc-windows-msvc`, but nobody has run it there. The Java and default install paths are guesses: set `JAVA` or `MC_INSTALL` if they are wrong, and check that the `Launching …` line says Java 17.
- On Windows, building needs the Visual Studio C++ Build Tools (Rust's default toolchain uses their linker). Run the script in Git Bash.
- On Windows, a headless game that has no world loaded, or doesn't answer `quit`, is killed without a chance to save.
- Offline mode: multiplayer servers with `online-mode=true` reject the client.
- Forge must already be installed by CurseForge. Launch the instance from the app once after changing the Forge version.
- Headless: the hidden client loses focus, so the pause menu opens and the integrated server stops ticking unless `options.txt` has `pauseOnLostFocus:false`. Loading and joining aren't affected.
