import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

PLACEHOLDER = re.compile(r"\{\{passage:([^}]+)\}\}")
DEFAULT_MANIFEST = Path("/etc/forge/passage-templates.json")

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


def compute_stamp(entry: dict, secrets: list[str], store: Path) -> str:
    meta = f"{entry['template']}\n{entry['owner']}:{entry['group']}\n{entry['mode']}\n"
    h = hashlib.sha256(meta.encode())
    for name in secrets:
        age_file = store / f"{name}.age"
        if not age_file.is_file():
            sys.exit(f"error: passage secret not found: {age_file}")
        digest = hashlib.sha256(age_file.read_bytes()).hexdigest()
        h.update(f"{name}={digest}\n".encode())
    return h.hexdigest()


def target_exists(target: Path) -> bool:
    try:
        if target.is_file() and not target.is_symlink():
            return True
    except PermissionError:
        pass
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


def install_atomic(target: Path, content: str, owner: str, group: str, mode: str) -> None:
    if subprocess.run(["sudo", "-v"]).returncode != 0:
        sys.exit("error: sudo authentication failed")
    proc = subprocess.run(
        ["sudo", "sh", "-c", ATOMIC_INSTALL_SH, "_", str(target), owner, group, mode],
        input=content,
        text=True,
    )
    if proc.returncode != 0:
        sys.exit(f"error: failed to install {target}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Sync system secret templates from passage.")
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument("--dry", action="store_true", help="Print actions without performing them.")
    parser.add_argument("--force", action="store_true", help="Re-render all templates even if unchanged.")
    args = parser.parse_args()

    if os.geteuid() == 0:
        sys.exit("error: run passage-sync as your normal user (it invokes sudo as needed)")

    if not args.manifest.is_file():
        return

    manifest: dict[str, dict] = json.loads(args.manifest.read_text(encoding="utf-8"))
    if not manifest:
        return

    store = Path(os.environ.get("PASSAGE_DIR") or Path.home() / ".passage/store")
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "forge-passage-system"
    passage_bin = shutil.which("passage") or "/run/current-system/sw/bin/passage"

    secret_cache: dict[str, str] = {}
    units_to_restart: list[str] = []

    for target_str, entry in sorted(manifest.items()):
        target = Path(target_str)
        template = Path(entry["template"])
        text = template.read_text(encoding="utf-8")
        secret_names = sorted(set(PLACEHOLDER.findall(text)))

        stamp = compute_stamp(entry, secret_names, store)
        stamp_file = state / f"{hashlib.sha256(target_str.encode()).hexdigest()}.stamp"

        stamp_matches = stamp_file.is_file() and stamp_file.read_text(encoding="utf-8").strip() == stamp
        if not args.force and stamp_matches and target_exists(target):
            continue

        if args.dry:
            print(f"[dry-run] would render {target} ({', '.join(secret_names)})")
            units_to_restart.extend(entry.get("restartUnits", []))
            continue

        secrets = {name: decrypt(passage_bin, name, secret_cache) for name in secret_names}
        rendered = PLACEHOLDER.sub(lambda m: secrets[m.group(1)], text)

        print(f"Installing {target} ({entry['owner']}:{entry['group']} {entry['mode']})...", flush=True)
        install_atomic(target, rendered, entry["owner"], entry["group"], entry["mode"])

        state.mkdir(parents=True, exist_ok=True)
        stamp_file.write_text(stamp + "\n", encoding="utf-8")
        units_to_restart.extend(entry.get("restartUnits", []))

    unique_units = list(dict.fromkeys(units_to_restart))
    if not unique_units:
        return

    if args.dry:
        print(f"[dry-run] would restart systemd units: {', '.join(unique_units)}")
        return

    print(f"Restarting systemd units: {', '.join(unique_units)}...", flush=True)
    proc = subprocess.run(["sudo", "systemctl", "restart", *unique_units])
    if proc.returncode != 0:
        sys.exit(f"error: failed to restart units: {', '.join(unique_units)}")


if __name__ == "__main__":
    main()
