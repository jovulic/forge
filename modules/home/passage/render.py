import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

PLACEHOLDER = re.compile(r"\{\{passage:([^}]+)\}\}")


def compute_stamp(template: Path, mode: str, secrets: list[str], store: Path) -> str:
    h = hashlib.sha256(f"{template}\n{mode}\n".encode())
    for name in secrets:
        age_file = store / f"{name}.age"
        if not age_file.is_file():
            sys.exit(f"error: passage secret not found: {age_file}")
        digest = hashlib.sha256(age_file.read_bytes()).hexdigest()
        h.update(f"{name}={digest}\n".encode())
    return h.hexdigest()


def decrypt(passage_bin: str, name: str) -> str:
    print(f"Decrypting passage secret '{name}'...", flush=True)
    proc = subprocess.run([passage_bin, "show", name], stdout=subprocess.PIPE, text=True)
    if proc.returncode != 0:
        sys.exit(f"error: failed to decrypt passage secret '{name}'")
    first_line = proc.stdout.partition("\n")[0]
    if not first_line:
        sys.exit(f"error: passage secret '{name}' is empty")
    return first_line


def write_atomic(target: Path, content: str, mode: int) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".passage-tmp-", dir=target.parent)
    tmp = Path(tmp_name)
    try:
        os.chmod(tmp, mode)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(content)
        if target.is_symlink():
            target.unlink()
        tmp.replace(target)
    except Exception:
        tmp.unlink(missing_ok=True)
        raise


def main() -> None:
    template, target, mode_str = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    mode = int(mode_str, 8)
    store = Path(os.environ.get("PASSAGE_DIR") or Path.home() / ".passage/store")
    state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "forge-passage"

    text = template.read_text(encoding="utf-8")
    secret_names = sorted(set(PLACEHOLDER.findall(text)))

    stamp = compute_stamp(template, mode_str, secret_names, store)
    stamp_file = state / f"{hashlib.sha256(str(target).encode()).hexdigest()}.stamp"

    is_regular = target.is_file() and not target.is_symlink()
    if is_regular and stamp_file.is_file() and stamp_file.read_text().strip() == stamp:
        os.chmod(target, mode)
        return

    if os.environ.get("DRY_RUN"):
        print(f"[dry-run] would render {target} ({', '.join(secret_names)})")
        return

    passage_bin = shutil.which("passage") or "/run/current-system/sw/bin/passage"
    secrets = {name: decrypt(passage_bin, name) for name in secret_names}
    rendered = PLACEHOLDER.sub(lambda m: secrets[m.group(1)], text)

    write_atomic(target, rendered, mode)
    state.mkdir(parents=True, exist_ok=True)
    stamp_file.write_text(stamp + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
