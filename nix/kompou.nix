{
  lib,
  stdenvNoCC,
  fetchurl,
  _7zz,
  versionCheckHook,
}:
let
  version = "1.3.2";
  platforms = {
    aarch64-darwin = {
      name = "macos-universal";
      sha256 = "2ba93ebf7ea2ff6954fde10de33c3c5db3b8062416d3a7eca3a569d1dffa0170";
    };
    aarch64-linux = {
      name = "linux-arm64";
      sha256 = "ac5d367cfeff8e1a106d8f6517ed94f60f94bff78946cb62fb08b90fdd510149";
    };
    x86_64-linux = {
      name = "linux-x64";
      sha256 = "6a9da7ed7042b750aaaaa7a932be07205fee456f7fd110f8dd67920c4c5b68b6";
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
