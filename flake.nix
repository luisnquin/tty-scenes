{
  description = "Animated scenes drawn with text, for terminals and Linux virtual consoles";

  inputs.nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-unstable";

  outputs = {nixpkgs, ...}: {
    packages = nixpkgs.lib.genAttrs ["x86_64-linux" "aarch64-linux"] (system: {
      default = nixpkgs.legacyPackages.${system}.callPackage ./. {};
    });
  };
}
