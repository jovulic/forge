{
  writeScriptBin,
  python3,
}:
writeScriptBin "passage-sync" ''
  #!${python3}/bin/python3
  ${builtins.readFile ./passage-sync.py}
''
