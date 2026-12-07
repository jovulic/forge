# shellcheck shell=bash

set -efo pipefail

echo "secrets" | figlet

if ! command -v passage-sync >/dev/null 2>&1; then
	echo "error: 'passage-sync' is not installed. Apply your system configuration first." >&2
	exit 1
fi

command=("passage-sync")

if [[ -n "${args[scope]}" ]]; then
	command+=("${args[scope]}")
fi

if [[ -n "${args['--dry']}" ]]; then
	command+=("--dry")
fi

if [[ -n "${args['--force']}" ]]; then
	command+=("--force")
fi

"${command[@]}"
