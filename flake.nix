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
          cliAssets = {
            x86_64-linux = {
              version = "0.1.79";
              platform = "linux-x86_64";
              hash = "sha256-9kcS0vmY4rvCJNeVju/3POiZISbQDsmmTUOl2otCSZc=";
            };

            aarch64-linux = {
              version = "0.1.79";
              platform = "linux-aarch64";
              hash = "sha256-F8bd76t7OfYMlh0p2IMYdO0pwhWkdvBSlP35gYr6QPM=";
            };

            aarch64-darwin = {
              version = "0.1.77";
              platform = "macos-arm64";
              hash = "sha256-C8XXHK1aWh7DJIeLsWU4QT2dVyXlScRqBwuq/bkPdWY=";
            };
          };

          gui = pkgs.callPackage ./packages/strata-gui.nix {
            version = "0.2.29";
            hash = "sha256-MAt/MAjehkfO7PRvJl/iaASCa9U+CIBmCtfkbA72bds=";
          };

          cli = pkgs.callPackage ./packages/strata-cli.nix {
            inherit (cliAssets.${system}) version platform hash;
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
