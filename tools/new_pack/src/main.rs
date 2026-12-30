//! The JSON and text work of new-pack.sh, which builds and runs this. Not meant to be run by hand, and not
//! copied into new packs. See TEMPLATE.md.

use serde_json::Value;
use std::fs;
use std::path::Path;
use std::process::ExitCode;

const USAGE: &str = "\
Usage (called by new-pack.sh):
  new-pack instance <minecraftinstance.json>        print the Minecraft version and the mod loader
  new-pack fill <list-file> <pack-dir> <value>...   fill the placeholders in the listed files";

/// In the order new-pack.sh passes the values. __MOD_*__ is left alone: those belong to mod-src/_template/.
const KEYS: [&str; 11] = [
    "__PACK_ID__",
    "__PACK_NAME__",
    "__PACK_CLASS__",
    "__PACK_UPPER__",
    "__PACK_DESCRIPTION__",
    "__AUTHOR__",
    "__GROUP__",
    "__GROUP_PATH__",
    "__FORGE_VERSION__",
    "__RCON_PORT__",
    "__DATE__",
];

fn read(path: &Path) -> Result<Vec<u8>, String> {
    fs::read(path).map_err(|e| format!("can't read {}: {e}", path.display()))
}

fn instance(file: &Path) -> Result<(), String> {
    let json: Value = serde_json::from_slice(&read(file)?).map_err(|e| format!("can't parse {}: {e}", file.display()))?;
    let text = |value: &Value| value.as_str().unwrap_or_default().to_string();
    println!("{} {}", text(&json["gameVersion"]), text(&json["baseModLoader"]["name"]));
    Ok(())
}

fn fill(list: &Path, root: &Path, values: &[&str]) -> Result<(), String> {
    let list = String::from_utf8(read(list)?).map_err(|e| format!("the file list isn't UTF-8: {e}"))?;
    for name in list.lines() {
        let path = root.join(name);
        // Jars and other binaries aren't UTF-8.
        let Ok(old) = String::from_utf8(read(&path)?) else { continue };
        let new = KEYS.iter().zip(values).fold(old.clone(), |text, (key, value)| text.replace(key, value));
        if new != old {
            fs::write(&path, new).map_err(|e| format!("can't write {}: {e}", path.display()))?;
        }
    }
    Ok(())
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let args: Vec<&str> = args.iter().map(String::as_str).collect();
    let result = match args[..] {
        ["instance", file] => instance(Path::new(file)),
        ["fill", list, root, ref values @ ..] if values.len() == KEYS.len() => fill(Path::new(list), Path::new(root), values),
        _ => {
            eprintln!("{USAGE}");
            return ExitCode::from(2);
        }
    };
    if let Err(message) = result {
        eprintln!("new-pack: {message}");
        return ExitCode::FAILURE;
    }
    ExitCode::SUCCESS
}
