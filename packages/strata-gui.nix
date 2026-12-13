{
  appimageTools,
  fetchurl,
  makeDesktopItem,
  runCommand,
  symlinkJoin,
  version,
  hash,
  releaseVersion,
}:
let
  pname = "strata-gui";

  appImage = fetchurl {
    url = "https://github.com/Niko1221/Strata/releases/download/v${releaseVersion}/Strata-${version}-linux-x86_64.AppImage";
    inherit hash;
  };

  # Wrap the AppImage using wrapType2.
  wrapped = appimageTools.wrapType2 {
    inherit pname version;
    src = appImage;
  };

  # Extract the icon from the AppImage so rofi can display it.
  icon = runCommand "${pname}-icon"
    {
      nativeBuildInputs = [ appimageTools.appimage-exec ];
    }
    ''
      mkdir -p $out/share/icons/hicolor/256x256/apps
      appimage-exec.sh -x extracted ${appImage}

      if [ -f extracted/usr/share/icons/hicolor/256x256/apps/strata.png ]; then
        cp extracted/usr/share/icons/hicolor/256x256/apps/strata.png $out/share/icons/hicolor/256x256/apps/${pname}.png
      elif [ -f extracted/usr/share/icons/hicolor/512x512/apps/strata.png ]; then
        cp extracted/usr/share/icons/hicolor/512x512/apps/strata.png $out/share/icons/hicolor/256x256/apps/${pname}.png
      elif [ -f extracted/usr/share/icons/hicolor/128x128/apps/strata.png ]; then
        cp extracted/usr/share/icons/hicolor/128x128/apps/strata.png $out/share/icons/hicolor/256x256/apps/${pname}.png
      else
        icon=$(find extracted -name "strata*.png" -path "*/icons/*" 2>/dev/null | head -1)
        if [ -n "$icon" ]; then
          cp "$icon" $out/share/icons/hicolor/256x256/apps/${pname}.png
        fi
      fi
    '';

  desktopEntry = makeDesktopItem {
    name = pname;
    desktopName = "Strata";
    comment = "Local AI, tuned to one model";
    genericName = "Strata";
    exec = "strata-gui";
    icon = pname;
    terminal = false;
    type = "Application";
    categories = [ "Development" "Utility" ];
    startupNotify = true;
    startupWMClass = "Strata";
  };
in
symlinkJoin {
  name = "${pname}-${version}";
  paths = [
    wrapped
    desktopEntry
    icon
  ];

  # Make sure the symlinkJoin exposes the original passthru metadata.
  passthru = wrapped.passthru or { };

  meta = wrapped.meta // {
    mainProgram = "strata-gui";
  };
}
