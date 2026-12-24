{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  versionCheckHook,
}:
let
  version = "1.3.3";
  platforms = {
    aarch64-darwin = {
      name = "macos-universal";
      sha256 = "bb39f12f27212bbdd682b63fc013aff12cdbf1ffe4f0e7a2907eebac9dde6d3e";
    };
    aarch64-linux = {
      name = "linux-arm64";
      sha256 = "fbe1137e4ea70e3f930e1cece335c3e12304e8e8df74076345080dcf03d1a071";
    };
    x86_64-linux = {
      name = "linux-x64";
      sha256 = "e5a43058b19579798bc15602f21d57961ff3dc62aae78b06051c23f65a6b446b";
    };
  };
  inherit (stdenvNoCC) hostPlatform;
  platform = platforms.${hostPlatform.system};
  extension = if hostPlatform.isDarwin then "dmg" else "tar.gz";
  sourceRoot = "kompou-${version}-${platform.name}";
in
stdenvNoCC.mkDerivation {
  pname = "kompou";
  inherit version sourceRoot;

  src = fetchurl {
    url = "https://github.com/cocotone/kompou/releases/download/v${version}/${sourceRoot}.${extension}";
    inherit (platform) sha256;
  };

  nativeBuildInputs = lib.optional hostPlatform.isDarwin _7zz;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 bin/kompou "$out/bin/kompou"
    install -Dm644 LICENSE "$out/share/licenses/kompou/LICENSE"
    cp -R licenses "$out/share/licenses/kompou/"
    mkdir -p "$out/share/kompou"
    cp -R practices "$out/share/kompou/"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Build Windows and macOS installers from a single definition";
    homepage = "https://github.com/cocotone/kompou";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "kompou";
    platforms = builtins.attrNames platforms;
  };
}
