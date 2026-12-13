{
  stdenvNoCC,
  fetchurl,
  version,
  hash,
  platform,
  releaseVersion,
}:
stdenvNoCC.mkDerivation {
  pname = "strata-cli";
  inherit version;
  dontUnpack = true;
  dontBuild = true;

  src = fetchurl {
    url = "https://github.com/Niko1221/Strata/releases/download/v${releaseVersion}/strata-control-${version}-${platform}.tar.gz";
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
