{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    zig = {
      url = "github:silversquirl/zig-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      zig,
      ...
    }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "aarch64-darwin"
        "aarch64-linux"
        "x86_64-linux"
      ];
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          kompou = pkgs.callPackage ./nix/kompou.nix { };
        in
        {
          inherit kompou;
          default = kompou;
        }
      );

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          compiler = zig.packages.${system}.zig_0_18_0_dev_1936;
        in
        {
          default = pkgs.mkShellNoCC {
            packages = [
              compiler
              compiler.zls
              self.packages.${system}.kompou
            ];
          };
        }
      );
    };
}
