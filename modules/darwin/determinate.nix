{ inputs, ... }:
{
  imports = [
    inputs.determinate.darwinModules.default
  ];

  determinateNix = {
    enable = true;

    # Determinate Nixd はディスクの空き容量に応じて GC を自動実行する。macOS でも同じ
    # 挙動に依存することを宣言的に固定しておく。macOS では Determinate が
    # /etc/nix/nix.conf を管理するため nix-darwin の nix.settings は使えず、追記は
    # determinateNix.customSettings から /etc/nix/nix.custom.conf へ書く。
    determinateNixd.garbageCollector.strategy = "automatic";

    # secure-enclave-key は Swift でビルドする。上流は Cachix にビルド済みの成果物を置いて
    # いるが、accept-flake-config が無効なので入力側の nixConfig は効かない。キャッシュを
    # 使わないとツールチェーンの取得とビルド (上流いわく約 700 MiB) が毎回走る。
    customSettings = {
      extra-substituters = [ "https://ryoppippi.cachix.org" ];
      extra-trusted-public-keys = [
        "ryoppippi.cachix.org-1:b2LbtWNvJeL/qb1B6TYOMK+apaCps4SCbzlPRfSQIms="
      ];
    };
  };
}
