{
  lib,
  stdenv,
  zig,
}:
stdenv.mkDerivation {
  pname = "tty-scenes";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [./build.zig ./build.zig.zon ./src];
  };
  nativeBuildInputs = [zig.hook];
  doCheck = true;
  meta.mainProgram = "tty-scenes";
}
