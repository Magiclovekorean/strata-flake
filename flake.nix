{
  description = "Flake for installing strata cli and strata gui (strata for llm inference)";

  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
  };

  outputs = inputs: let
    pkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;
  in {
    packages.x86_64-linux = {
      strata-gui = pkgs.callPackage ./packages/strata-gui.nix {
        version = "0.2.29";
        hash = "sha256-MAt/MAjehkfO7PRvJl/iaASCa9U+CIBmCtfkbA72bds=";
      };
      strata-cli = pkgs.callPackage ./packages/strata-cli.nix {
        version = "0.1.79";
        hash = "sha256-9kcS0vmY4rvCJNeVju/3POiZISbQDsmmTUOl2otCSZc=";
      };
    };
  };
}
