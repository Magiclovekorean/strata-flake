{
  appimageTools,
  fetchurl,
  version,
  hash,
  releaseVersion,
}:
appimageTools.wrapType2 {
  pname = "strata-gui";
  inherit version;
  src = fetchurl {
    url = "https://github.com/Niko1221/Strata/releases/download/v${releaseVersion}/Strata-${version}-linux-x86_64.AppImage";
    inherit hash;
  };
}
