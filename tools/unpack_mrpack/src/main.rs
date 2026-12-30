//! Unpacks a Modrinth .mrpack into an instance folder, or seeds mods.json from its index.
//! Template-only: not copied into new packs. See restructure/README.md.

use serde::Deserialize;
use serde_json::{json, Value};
use sha1::{Digest, Sha1};
use std::collections::{BTreeMap, BTreeSet};
use std::fs::{self, File};
use std::io::{ErrorKind, Read};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::time::Duration;
use url::Url;
use zip::ZipArchive;

const INDEX: &str = "modrinth.index.json";
/// The download hosts the mrpack format allows.
const HOSTS: [&str; 4] = ["cdn.modrinth.com", "github.com", "raw.githubusercontent.com", "gitlab.com"];
/// Later wins.
const OVERRIDES: [&str; 2] = ["overrides/", "client-overrides/"];
/// The folders mods.json covers, and their file type.
const FOLDERS: [(&str, &str); 3] = [("mods", ".jar"), ("resourcepacks", ".zip"), ("shaderpacks", ".zip")];

const HELP: &str = "\
Usage: restructure/unpack-mrpack.sh <pack.mrpack> <instance-dir> [--dry-run | --manifest]
Downloads every client file listed in modrinth.index.json, checking its size and SHA-1, then copies overrides/
and client-overrides/ on top. Never replaces a file that differs from what it would write, except an override
replacing another file from the same pack.
  --dry-run   list what would be written
  --manifest  after new-pack.sh: only add the index's mods, resource packs and shader packs to
              <instance-dir>/mods.json, with the index's URL and SHA-1, for ./fetch.sh --generate to keep
  --help      show this text";

#[derive(PartialEq)]
enum Mode {
    Unpack,
    DryRun,
    Manifest,
}

struct Options {
    pack: PathBuf,
    instance: PathBuf,
    mode: Mode,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Index {
    name: String,
    version_id: String,
    dependencies: BTreeMap<String, String>,
    files: Vec<Entry>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Entry {
    path: String,
    downloads: Vec<String>,
    file_size: u64,
    hashes: Hashes,
    env: Option<Env>,
}

#[derive(Deserialize)]
struct Hashes {
    sha1: String,
}

#[derive(Deserialize)]
struct Env {
    client: Option<String>,
}

type Pack = ZipArchive<File>;
/// Path in the instance -> index in the zip.
type Overrides = BTreeMap<String, usize>;

/// The options, or None for --help.
fn parse(args: impl Iterator<Item = String>) -> Result<Option<Options>, String> {
    let (mut paths, mut mode) = (Vec::new(), Mode::Unpack);
    for arg in args {
        let chosen = match arg.as_str() {
            "--help" | "-h" => return Ok(None),
            "--dry-run" => Mode::DryRun,
            "--manifest" => Mode::Manifest,
            option if option.starts_with('-') => return Err(format!("unknown option {option} (see --help)")),
            _ => {
                paths.push(PathBuf::from(arg));
                continue;
            }
        };
        if mode != Mode::Unpack && mode != chosen {
            return Err("--dry-run and --manifest can't be combined".into());
        }
        mode = chosen;
    }
    let [pack, instance] = <[PathBuf; 2]>::try_from(paths).map_err(|_| "needs a pack and an instance folder (see --help)")?;
    Ok(Some(Options { pack, instance, mode }))
}

fn sha1_hex(data: &[u8]) -> String {
    Sha1::digest(data).iter().map(|b| format!("{b:02x}")).collect()
}

fn read(path: &Path) -> Result<Vec<u8>, String> {
    fs::read(path).map_err(|e| format!("can't read {}: {e}", path.display()))
}

fn write(path: &Path, data: &[u8]) -> Result<(), String> {
    fs::create_dir_all(path.parent().unwrap_or(path))
        .and_then(|()| fs::write(path, data))
        .map_err(|e| format!("can't write {}: {e}", path.display()))
}

fn unzip(pack: &mut Pack, index: usize) -> Result<Vec<u8>, String> {
    let mut data = Vec::new();
    let mut file = pack.by_index(index).map_err(|e| format!("can't read the pack: {e}"))?;
    file.read_to_end(&mut data).map_err(|e| format!("can't read a file from the pack: {e}"))?;
    Ok(data)
}

/// root/name, refusing anything that would land outside root or in a git folder. root must be canonical.
fn target(root: &Path, name: &str) -> Result<PathBuf, String> {
    let bad = || format!("unsafe path in the pack: {name:?}");
    let parts: Vec<&str> = name.split('/').filter(|p| !p.is_empty() && *p != ".").collect();
    // .GIT is .git on the default macOS and Windows file systems.
    let unsafe_part = |p: &&str| *p == ".." || p.eq_ignore_ascii_case(".git");
    if parts.is_empty() || name.starts_with('/') || name.contains(['\\', ':', '\0']) || parts.iter().any(unsafe_part) {
        return Err(bad());
    }
    // A symlink that is already there must not lead outside, or nowhere.
    let mut path = root.to_path_buf();
    let mut exists = true;
    for part in parts {
        path.push(part);
        if !exists {
            continue;
        }
        match fs::symlink_metadata(&path) {
            Ok(_) => {
                let real = fs::canonicalize(&path).map_err(|_| bad())?;
                if real == root || !real.starts_with(root) {
                    return Err(bad());
                }
            }
            Err(e) if e.kind() == ErrorKind::NotFound => exists = false,
            Err(e) => return Err(format!("can't check {}: {e}", path.display())),
        }
    }
    Ok(path)
}

fn download(agent: &ureq::Agent, entry: &Entry) -> Result<Vec<u8>, String> {
    for link in &entry.downloads {
        let url = Url::parse(link).ok().filter(|u| u.scheme() == "https" && u.host_str().is_some_and(|h| HOSTS.contains(&h)));
        let Some(url) = url else {
            return Err(format!("{}: download host not allowed: {link}", entry.path));
        };
        let result = agent.request_url("GET", &url).call().map_err(|e| e.to_string()).and_then(|response| {
            let mut data = Vec::new();
            // One byte more than expected is enough to see that the size is wrong.
            let mut body = response.into_reader().take(entry.file_size.saturating_add(1));
            body.read_to_end(&mut data).map_err(|e| format!("{link}: {e}"))?;
            Ok(data)
        });
        match result {
            Ok(data) if data.len() as u64 == entry.file_size && sha1_hex(&data) == entry.hashes.sha1 => return Ok(data),
            Ok(_) => eprintln!("  {link}: size or SHA-1 mismatch"),
            Err(e) => eprintln!("  {e}"),
        }
    }
    Err(format!("no working download for {}", entry.path))
}

/// Adds the Modrinth-hosted mods, resource packs and shader packs that mods.json doesn't list yet.
fn seed_manifest(root: &Path, entries: &[Entry], overrides: &Overrides) -> Result<(), String> {
    let path = root.join("mods.json");
    if !path.is_file() {
        return Err(format!("{} not found: run new-pack.sh first", path.display()));
    }
    let invalid = |e: String| format!("{}: {e}", path.display());
    let mut manifest: Value = serde_json::from_slice(&read(&path)?).map_err(|e| invalid(e.to_string()))?;
    let manifest_map = manifest.as_object_mut().ok_or_else(|| invalid("not a JSON object".into()))?;
    let mut added = 0;
    for entry in entries {
        let Some((folder, file)) = entry.path.rsplit_once('/') else { continue };
        let Some(url) = entry.downloads.first() else { continue };
        if overrides.contains_key(&entry.path)
            || !FOLDERS.iter().any(|(name, suffix)| *name == folder && file.ends_with(suffix))
            || !url.starts_with("https://cdn.modrinth.com/data/")
        {
            continue;
        }
        let listed = manifest_map.entry(folder).or_insert_with(|| json!([]));
        let listed = listed.as_array_mut().ok_or_else(|| invalid(format!("{folder} is not a list")))?;
        if listed.iter().any(|e| e["file"] == file) {
            continue;
        }
        let mut new = json!({
            "file": file, "source": "modrinth", "sha1": entry.hashes.sha1, "size": entry.file_size, "url": url,
        });
        // https://cdn.modrinth.com/data/<project>/versions/<version>/<file>
        if let ["https:", "", _, "data", project, "versions", version, ..] = url.split('/').collect::<Vec<_>>()[..] {
            new["page"] = format!("https://modrinth.com/mod/{project}/version/{version}").into();
        }
        listed.push(new);
        added += 1;
    }
    let text = serde_json::to_string_pretty(&manifest).map_err(|e| e.to_string())?;
    write(&path, format!("{text}\n").as_bytes())?;
    println!("Added {added} entries to {}. Now run ./fetch.sh --generate there.", path.display());
    Ok(())
}

fn read_index(pack: &mut Pack) -> Result<Index, String> {
    let at = pack.index_for_name(INDEX).ok_or_else(|| format!("the pack has no {INDEX}"))?;
    let invalid = |e: serde_json::Error| format!("{INDEX}: {e}");
    let index: Value = serde_json::from_slice(&unzip(pack, at)?).map_err(invalid)?;
    if index["formatVersion"] != 1 || index["game"] != "minecraft" {
        return Err(format!("{INDEX}: unsupported format"));
    }
    serde_json::from_value(index).map_err(invalid)
}

fn list_overrides(pack: &Pack) -> Result<Overrides, String> {
    let names: Result<Vec<_>, _> = pack.file_names().collect();
    let names = names.map_err(|e| format!("bad file name in the pack: {e}"))?;
    let mut overrides = Overrides::new();
    for prefix in OVERRIDES {
        for name in names.iter().filter(|n| !n.ends_with('/')) {
            if let (Some(path), Some(at)) = (name.strip_prefix(prefix), pack.index_for_name(name)) {
                overrides.insert(path.to_string(), at);
            }
        }
    }
    Ok(overrides)
}

fn run(options: &Options) -> Result<(), String> {
    let missing = || format!("{} is not a folder: create the instance first", options.instance.display());
    let root = fs::canonicalize(&options.instance).ok().filter(|r| r.is_dir()).ok_or_else(missing)?;
    let cant_open = |e: String| format!("can't open {}: {e}", options.pack.display());
    let file = File::open(&options.pack).map_err(|e| cant_open(e.to_string()))?;
    let mut pack = ZipArchive::new(file).map_err(|e| cant_open(e.to_string()))?;

    let index = read_index(&mut pack)?;
    let dependencies: Vec<String> = index.dependencies.iter().map(|(k, v)| format!("{k} {v}")).collect();
    println!("{} {} ({})", index.name, index.version_id, dependencies.join(", "));

    let overrides = list_overrides(&pack)?;
    let server_only = |e: &Entry| e.env.as_ref().is_some_and(|env| env.client.as_deref() == Some("unsupported"));
    let (skipped, downloads): (Vec<Entry>, Vec<Entry>) = index.files.into_iter().partition(server_only);

    if options.mode == Mode::Manifest {
        return seed_manifest(&root, &downloads, &overrides);
    }

    // Check every path and conflict before writing anything.
    let mut conflicts = BTreeSet::new();
    for entry in &downloads {
        let path = target(&root, &entry.path)?;
        if !overrides.contains_key(&entry.path) && path.exists() && sha1_hex(&read(&path)?) != entry.hashes.sha1 {
            conflicts.insert(entry.path.as_str());
        }
    }
    for (name, at) in &overrides {
        let path = target(&root, name)?;
        if path.exists() && read(&path)? != unzip(&mut pack, *at)? {
            conflicts.insert(name);
        }
    }
    if !conflicts.is_empty() {
        let list: Vec<&str> = conflicts.into_iter().collect();
        return Err(format!("these exist with other contents, nothing was written:\n  {}", list.join("\n  ")));
    }

    if options.mode == Mode::DryRun {
        let names: BTreeSet<&str> = downloads.iter().map(|e| e.path.as_str()).chain(overrides.keys().map(String::as_str)).collect();
        for name in names {
            println!("{}{name}", if overrides.contains_key(name) { "override  " } else { "download  " });
        }
    } else {
        let agent = ureq::AgentBuilder::new()
            .user_agent("unpack-mrpack")
            .try_proxy_from_env(true)
            .timeout_connect(Duration::from_secs(60))
            .timeout_read(Duration::from_secs(60))
            .build();
        for (number, entry) in downloads.iter().enumerate() {
            let path = target(&root, &entry.path)?;
            if overrides.contains_key(&entry.path) || path.exists() {
                continue;
            }
            println!("[{}/{}] {}", number + 1, downloads.len(), entry.path);
            write(&path, &download(&agent, entry)?)?;
        }
        for (name, at) in &overrides {
            write(&target(&root, name)?, &unzip(&mut pack, *at)?)?;
        }
    }

    let verb = if options.mode == Mode::DryRun { "Would write" } else { "Wrote" };
    println!("{verb} {} downloads and {} override files to {}", downloads.len(), overrides.len(), root.display());
    for entry in &skipped {
        println!("skipped (server only): {}", entry.path);
    }
    Ok(())
}

fn main() -> ExitCode {
    let (message, code) = match parse(std::env::args().skip(1)) {
        Ok(None) => {
            println!("{HELP}");
            return ExitCode::SUCCESS;
        }
        Ok(Some(options)) => match run(&options) {
            Ok(()) => return ExitCode::SUCCESS,
            Err(message) => (message, 1),
        },
        Err(message) => (message, 2),
    };
    eprintln!("unpack-mrpack: {message}");
    ExitCode::from(code)
}
