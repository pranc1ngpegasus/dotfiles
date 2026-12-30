{
  lib,
  stdenvNoCC,
  buildGoModule,
  fetchPnpmDeps,
  pnpm_10,
  pnpmConfigHook,
  nodejs,
  src,
}:

let
  version = lib.removePrefix "v" (lib.trim (builtins.readFile "${src}/VERSION"));
  pname = "noodle";

  ui = stdenvNoCC.mkDerivation {
    pname = "${pname}-ui";
    inherit version src;

    nativeBuildInputs = [
      nodejs
      pnpm_10
      pnpmConfigHook
    ];

    pnpmDeps = fetchPnpmDeps {
      pname = "${pname}-ui";
      inherit version src;
      pnpm = pnpm_10;
      fetcherVersion = 5;
      pnpmWorkspaces = [ "noodle-ui" ];
      hash = "sha256-nG9KFJTfSctsFjnxal9kWr+PxKHllNCrzfqyVHqnK+I=";
    };

    pnpmWorkspaces = [ "noodle-ui" ];

    buildPhase = ''
      runHook preBuild
      pnpm --filter noodle-ui build
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out
      cp -r ui/dist/client/. $out/
      runHook postInstall
    '';
  };
in
buildGoModule {
  inherit pname version src;

  subPackages = [ "." ];

  vendorHash = "sha256-S+LBobkghLt78uStAZPNytVVAgCNW5bAAIi6e/LMSdk=";

  env.CGO_ENABLED = "0";

  # Go のビルド時に ui/dist/client を埋め込むため、事前にビルドした UI を配置する。
  preBuild = ''
    mkdir -p ui/dist/client
    cp -r ${ui}/. ui/dist/client/
  '';

  doCheck = false;

  meta = {
    description = "Orchestrate agents using skills";
    homepage = "https://github.com/poteto/noodle";
    license = lib.licenses.mit;
    mainProgram = "noodle";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
