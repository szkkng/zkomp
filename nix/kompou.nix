{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  versionCheckHook,
}:
let
  release = lib.importJSON ../kompou.json;
  inherit (release) version;
  platforms = {
    aarch64-darwin = "macos-universal";
    aarch64-linux = "linux-arm64";
    x86_64-linux = "linux-x64";
  };
  inherit (stdenvNoCC) hostPlatform;
  platform = platforms.${hostPlatform.system};
  extension = if hostPlatform.isDarwin then "dmg" else "tar.gz";
  sourceRoot = "kompou-${version}-${platform}";
in
stdenvNoCC.mkDerivation {
  pname = "kompou";
  inherit version sourceRoot;

  src = fetchurl {
    url = "https://github.com/cocotone/kompou/releases/download/v${version}/${sourceRoot}.${extension}";
    sha256 = release.sha256.${platform};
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
