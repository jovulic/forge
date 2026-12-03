# Override until nixpkgs ships rage >= 0.13.0 (native PQ age1tagpq1... + pinentry support).
{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  installShellFiles,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "rage";
  version = "0.13.0";

  src = fetchFromGitHub {
    owner = "str4d";
    repo = "rage";
    tag = "v${finalAttrs.version}";
    hash = "sha256-WoMvIuZpDbkr8UWR09fIz0WPQAZxwHK2JxEd2OCCUqQ=";
  };

  cargoHash = "sha256-4jnK6WcnDvIY0E4ttyQlbztR0b1WLqfgnJck7pOMAPc=";

  nativeBuildInputs = [
    installShellFiles
  ];

  # cargo test has an x86-only dependency; skip cli_tests which expects optional rage-mount binary
  doCheck = stdenv.hostPlatform.isx86;
  checkFlags = [
    "--skip=cli_tests"
  ];

  RAGE_ASSETS_DIR = "rage-assets";

  postInstall = ''
    if [ -d rage-assets/manpages/man1 ]; then
      installManPage rage-assets/manpages/man1/*
    fi
    if [ -d rage-assets/completions ]; then
      installShellCompletion \
        --bash rage-assets/completions/*.bash \
        --fish rage-assets/completions/*.fish \
        --zsh rage-assets/completions/_*
    fi
  '';

  meta = {
    description = "Simple, secure and modern encryption tool with small explicit keys, no config options, and UNIX-style composability";
    homepage = "https://github.com/str4d/rage";
    changelog = "https://github.com/str4d/rage/blob/v${finalAttrs.version}/rage/CHANGELOG.md";
    license = with lib.licenses; [
      asl20
      mit
    ];
    mainProgram = "rage";
  };
})
