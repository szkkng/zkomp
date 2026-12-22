{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  versionCheckHook,
}:
let
  manifest = lib.importJSON ../src/releases.json;
  inherit (manifest) version;
  platforms = {
    aarch64-darwin = "macos-universal";
    aarch64-linux = "linux-arm64";
    x86_64-linux = "linux-x64";
  };
  inherit (stdenvNoCC) hostPlatform;
  platform = platforms.${hostPlatform.system};
  asset = manifest.assets.${platform};
in
stdenvNoCC.mkDerivation {
  pname = "kompou";
  inherit version;

  src = fetchurl {
    inherit (asset) url sha256;
  };

  nativeBuildInputs = lib.optional hostPlatform.isDarwin _7zz;
  sourceRoot = "kompou-${version}-${platform}";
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
