{
  description = "Flake for installing Strata CLI and GUI for local LLM inference";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
  };

  outputs = inputs @ {self, ...}: {
    packages =
      builtins.mapAttrs
      (
        system: pkgs: let
          versions = builtins.fromJSON (builtins.readFile ./packages/versions.json);

          cliAssets = versions.cli.assets;

          gui = pkgs.callPackage ./packages/strata-gui.nix {
            version = versions.gui.version;
            hash = versions.gui.hash;
            releaseVersion = versions.gui.releaseVersion;
          };

          cli = pkgs.callPackage ./packages/strata-cli.nix {
            inherit (cliAssets.${system}) version platform hash;
            releaseVersion = versions.cli.releaseVersion;
          };
        in
          {
            default =
              if system == "x86_64-linux"
              then
                pkgs.symlinkJoin {
                  name = "strata";
                  paths = [
                    cli
                    gui
                  ];
                }
              else cli;

            strata-cli = cli;
          }
          // pkgs.lib.optionalAttrs (system == "x86_64-linux") {
            strata-gui = gui;
          }
      )
      (
        builtins.intersectAttrs
        {
          x86_64-linux = null;
          aarch64-linux = null;
          aarch64-darwin = null;
        }
        inputs.nixpkgs.legacyPackages
      );
  };
}
