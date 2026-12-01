# numtide/llm-agents.nix の packages/grok/package.nix を unified (2.x) チャネル向けに
# 差し替えた派生である。取得元の URL とチャネル、同梱ランタイムの扱いだけが異なる。
{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  glibc,
  zlib,
  openssl,
}:

let
  versionData = builtins.fromJSON (builtins.readFile ./hashes.json);

  # unified フィードは agent-host という単一の実行ファイルを配る。grok と agent は
  # 同じバイナリを argv[0] で切り替えて動く。
  platformMap = {
    x86_64-linux = "linux-x86_64";
    aarch64-linux = "linux-aarch64";
    aarch64-darwin = "macos-aarch64";
    x86_64-darwin = "macos-x86_64";
  };
  system = stdenv.hostPlatform.system;
  platform = platformMap.${system} or (throw "grok-unified は ${system} に対応していない");

  src = fetchurl {
    url = "https://storage.googleapis.com/grok-build-public-artifacts/cli/unified/agent-host-${versionData.version}-${platform}";
    hash = versionData.hashes.${system};
  };

  # Grok 2.x は起動時に同梱の Node ランタイムを $GROK_HOME へ展開し、それを
  # 実行する。その Node は libstdc++ などに動的リンクしており、NixOS では
  # /lib64 のローダ (programs.nix-ld が nix-ld を置く) と NIX_LD /
  # NIX_LD_LIBRARY_PATH が無いと起動できない。ラッパーでこの 2 つを固定し、
  # サービスや子プロセスにも継承させる。
  runtimeLibs = lib.makeLibraryPath [
    stdenv.cc.cc.lib
    glibc
    zlib
    openssl
  ];
  dynamicLinker = "${glibc}/lib/ld-linux-${
    if stdenv.hostPlatform.isAarch64 then "aarch64" else "x86-64"
  }.so.2";
in
stdenv.mkDerivation {
  pname = "grok-unified";
  inherit (versionData) version;

  inherit src;

  dontUnpack = true;
  dontStrip = true;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    install -Dm755 $src $out/libexec/grok/agent-host

    # 自己更新を止める。Nix store のバイナリは書き換えられないため、更新は
    # nixos-rebuild switch で新しい世代に切り替えて反映する。
    for name in grok agent; do
      makeWrapper $out/libexec/grok/agent-host $out/bin/$name \
        --argv0 $name \
        --set GROK_DISABLE_AUTOUPDATER 1 \
        ${lib.optionalString stdenv.hostPlatform.isLinux ''
          --set-default NIX_LD ${dynamicLinker} \
          --set-default NIX_LD_LIBRARY_PATH ${runtimeLibs}
        ''}
    done

    runHook postInstall
  '';

  doInstallCheck = true;
  postInstallCheck = ''
    $out/bin/grok --no-auto-update --version
    $out/bin/agent --no-auto-update --version
  '';

  meta = with lib; {
    description = "Grok Build 2.x (unified build), xAI's agentic coding tool";
    homepage = "https://x.ai";
    changelog = "https://docs.grok.com/build/whats-new";
    license = licenses.unfree;
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    mainProgram = "grok";
    platforms = builtins.attrNames platformMap;
  };
}
