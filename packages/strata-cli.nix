{
  stdenvNoCC,
  fetchurl,
  version,
  hash,
}:
stdenvNoCC.mkDerivation {
  pname = "strata-cli";
  inherit version;
  dontUnpack = true;
  dontBuild = true;

  src = fetchurl {
    url = "https://github.com/Niko1221/Strata/releases/latest/download/strata-control-${version}-linux-x86_64.tar.gz";
    inherit hash;
  };

  installPhase = ''
    mkdir -p "$out"
    tar -xzf "$src" -C "$out"
    test -f "$out/bin/strata"
    chmod +x "$out/bin/strata"
  '';
  meta.mainProgram = "strata";
}
