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
  # The icon is installed under its nominal size directory to follow the
  # freedesktop icon theme spec.
  icon = runCommand "${pname}-icon"
    {
      nativeBuildInputs = [ appimageTools.appimage-exec ];
    }
    ''
      appimage-exec.sh -x extracted ${appImage}

      install_icon() {
        local src="$1"
        # Parse the nominal size from paths like .../hicolor/256x256/apps/foo.png
        local size=$(echo "$src" | sed -n 's|.*/hicolor/\([0-9]\+x[0-9]\+\)/apps/.*|\1|p')
        if [ -z "$size" ]; then
          size="256x256"
        fi
        mkdir -p "$out/share/icons/hicolor/$size/apps"
        cp "$src" "$out/share/icons/hicolor/$size/apps/${pname}.png"
      }

      if [ -f extracted/usr/share/icons/hicolor/256x256/apps/strata.png ]; then
        install_icon extracted/usr/share/icons/hicolor/256x256/apps/strata.png
      elif [ -f extracted/usr/share/icons/hicolor/512x512/apps/strata.png ]; then
        install_icon extracted/usr/share/icons/hicolor/512x512/apps/strata.png
      elif [ -f extracted/usr/share/icons/hicolor/128x128/apps/strata.png ]; then
        install_icon extracted/usr/share/icons/hicolor/128x128/apps/strata.png
      else
        icon=$(find extracted -name "strata*.png" -path "*/icons/*" 2>/dev/null | head -1)
        if [ -n "$icon" ]; then
          install_icon "$icon"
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
