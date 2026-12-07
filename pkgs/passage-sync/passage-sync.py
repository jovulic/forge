import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

PLACEHOLDER = re.compile(r"\{\{passage:([^}]+)\}\}")

ATOMIC_INSTALL_SH = """
set -eu
umask 077
target="$1"
owner="$2"
group="$3"
mode="$4"
dir="$(dirname "$target")"
mkdir -p "$dir"
tmp="$(mktemp "$dir/.passage-tmp-XXXXXX")"
trap 'rm -f "$tmp"' EXIT
cat > "$tmp"
chown "$owner:$group" "$tmp"
chmod "$mode" "$tmp"
mv -f "$tmp" "$target"
trap - EXIT
"""


def compute_stamp(entry: dict, secrets: list[str], store: Path, privileged: bool) -> str:
    owner_line = f"{entry['owner']}:{entry['group']}\n" if privileged else ""
    h = hashlib.sha256(f"{entry['template']}\n{owner_line}{entry['mode']}\n".encode())
    for name in secrets:
        age_file = store / f"{name}.age"
        if not age_file.is_file():
            sys.exit(f"error: passage secret not found: {age_file}")
        digest = hashlib.sha256(age_file.read_bytes()).hexdigest()
        h.update(f"{name}={digest}\n".encode())
    return h.hexdigest()


def target_exists(target: Path, privileged: bool) -> bool:
    try:
        if target.is_file() and not target.is_symlink():
            return True
    except PermissionError:
        pass
    if not privileged:
        return False
    proc = subprocess.run(
        ["sudo", "test", "-f", str(target), "-a", "!", "-L", str(target)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return proc.returncode == 0


def decrypt(passage_bin: str, name: str, cache: dict[str, str]) -> str:
    if name in cache:
        return cache[name]
    print(f"Decrypting passage secret '{name}'...", flush=True)
    proc = subprocess.run([passage_bin, "show", name], stdout=subprocess.PIPE, text=True)
    if proc.returncode != 0:
        sys.exit(f"error: failed to decrypt passage secret '{name}'")
    first_line = proc.stdout.partition("\n")[0]
    if not first_line:
        sys.exit(f"error: passage secret '{name}' is empty")
    cache[name] = first_line
    return first_line


def install_user(target: Path, content: str, mode: str) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".passage-tmp-", dir=target.parent)
    tmp = Path(tmp_name)
    try:
        os.chmod(tmp, int(mode, 8))
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
        if target.is_symlink():
            target.unlink()
        tmp.replace(target)
    except Exception:
        tmp.unlink(missing_ok=True)
        raise


def install_privileged(target: Path, content: str, owner: str, group: str, mode: str) -> None:
    if subprocess.run(["sudo", "-v"]).returncode != 0:
        sys.exit("error: sudo authentication failed")
    proc = subprocess.run(
        ["sudo", "sh", "-c", ATOMIC_INSTALL_SH, "_", str(target), owner, group, mode],
        input=content,
        text=True,
    )
    if proc.returncode != 0:
        sys.exit(f"error: failed to install {target}")


def sync_scope(
    scope: str,
    manifest_path: Path,
    privileged: bool,
    *,
    store: Path,
    state: Path,
    passage_bin: str,
    secret_cache: dict[str, str],
    dry: bool,
    force: bool,
) -> None:
    if not manifest_path.is_file():
        return

    manifest: dict[str, dict] = json.loads(manifest_path.read_text(encoding="utf-8"))
    if not manifest:
        return

    units_to_restart: list[str] = []

    for target_key, entry in sorted(manifest.items()):
        target = Path(target_key) if privileged else Path.home() / target_key
        text = Path(entry["template"]).read_text(encoding="utf-8")
        secret_names = sorted(set(PLACEHOLDER.findall(text)))

        stamp = compute_stamp(entry, secret_names, store, privileged)
        stamp_id = hashlib.sha256(str(target).encode()).hexdigest()
        stamp_file = state / f"{scope}-{stamp_id}.stamp"

        stamp_matches = stamp_file.is_file() and stamp_file.read_text(encoding="utf-8").strip() == stamp
        if not force and stamp_matches and target_exists(target, privileged):
            continue

        if dry:
            print(f"[dry-run] ({scope}) would render {target} ({', '.join(secret_names)})")
            units_to_restart.extend(entry.get("restartUnits", []))
            continue

        secrets = {name: decrypt(passage_bin, name, secret_cache) for name in secret_names}
        rendered = PLACEHOLDER.sub(lambda m: secrets[m.group(1)], text)

        if privileged:
            print(f"Installing {target} ({entry['owner']}:{entry['group']} {entry['mode']})...", flush=True)
            install_privileged(target, rendered, entry["owner"], entry["group"], entry["mode"])
        else:
            print(f"Installing {target} ({entry['mode']})...", flush=True)
            install_user(target, rendered, entry["mode"])

        state.mkdir(parents=True, exist_ok=True)
        stamp_file.write_text(stamp + "\n", encoding="utf-8")
        units_to_restart.extend(entry.get("restartUnits", []))

    unique_units = list(dict.fromkeys(units_to_restart))
    if not unique_units:
        return

    if dry:
        print(f"[dry-run] ({scope}) would restart units: {', '.join(unique_units)}")
        return

    print(f"Restarting {scope} units: {', '.join(unique_units)}...", flush=True)
    cmd = ["sudo", "systemctl", "restart", *unique_units] if privileged else ["systemctl", "--user", "restart", *unique_units]
    if subprocess.run(cmd).returncode != 0:
        sys.exit(f"error: failed to restart {scope} units: {', '.join(unique_units)}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Sync home and system secret templates from passage.")
    parser.add_argument("scope", nargs="?", choices=["system", "home"], help="Limit sync to system or home templates.")
    parser.add_argument("--dry", action="store_true", help="Print actions without performing them.")
    parser.add_argument("--force", action="store_true", help="Re-render all templates even if unchanged.")
    args = parser.parse_args()

    if os.geteuid() == 0:
        sys.exit("error: run passage-sync as your normal user (it invokes sudo as needed)")

    store = Path(os.environ.get("PASSAGE_DIR") or Path.home() / ".passage/store")
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "forge-passage"
    passage_bin = shutil.which("passage") or "/run/current-system/sw/bin/passage"

    scopes = [
        ("system", Path("/etc/forge/passage-templates.json"), True),
        ("home", config_home / "forge/passage-templates.json", False),
    ]
    if args.scope:
        scopes = [s for s in scopes if s[0] == args.scope]

    secret_cache: dict[str, str] = {}
    for scope, manifest_path, privileged in scopes:
        sync_scope(
            scope,
            manifest_path,
            privileged,
            store=store,
            state=state,
            passage_bin=passage_bin,
            secret_cache=secret_cache,
            dry=args.dry,
            force=args.force,
        )


if __name__ == "__main__":
    main()
