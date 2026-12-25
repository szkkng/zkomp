{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    zig = {
      url = "github:silversquirl/zig-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kompou = {
      url = "github:szkkng/kompou-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      zig,
      kompou,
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
              kompou.packages.${system}.default
            ];
          };
        }
      );
    };
}
