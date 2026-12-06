{ lib }:
{
  # Read the first line of a secret from passage via builtins.shell.
  # Fails Nix evaluation if passage exits non-zero or returns an empty string
  # (e.g., on a missed YubiKey touch), preventing silent empty secrets.
  passageSecret =
    path:
    let
      value = builtins.shell ''
        val="$(passage show ${lib.escapeShellArg path})" || exit 1
        printf '%s' "$val" | head -n 1 | tr -d '\n'
      '';
    in
    assert lib.assertMsg (value != "") "Failed to read non-empty secret '${path}' from passage";
    value;
}
