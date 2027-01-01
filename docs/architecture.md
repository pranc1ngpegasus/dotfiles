# Architecture

## 全体像

```mermaid
graph TD
    flake["flake.nix"] --> darwinCfg["darwinConfigurations.M4MacBookAir"]
    flake --> nixosCfg["nixosConfigurations.nixos"]
    darwinCfg --> darwinHost["hosts/M4MacBookAir.nix"]
    darwinCfg --> darwinMods["modules/darwin"]
    nixosCfg --> nixosHost["hosts/nixos.nix"]
    nixosCfg --> nixosMods["modules/nixos"]
    darwinMods --> commonMods["modules/ 直下の共通モジュール"]
    nixosMods --> commonMods
    commonMods --> hm["modules/home-manager.nix"]
    hm --> darwinHome["home/darwin"]
    hm --> linuxHome["home/linux"]
    darwinHome --> baseHome["home/base"]
    linuxHome --> baseHome
```

## flake.nix

リポジトリ全体のエントリーポイントである。inputs を宣言し、`flake-parts.lib.mkFlake` で出力を合成する。`flake` 属性に `darwinConfigurations` と `nixosConfigurations` を並べ、どちらも `hosts/<host>.nix` と対応する `modules/<os>` をモジュールリストに指定する。`specialArgs` では `inputs` に加えて `isDarwin` を渡し、共通モジュールが OS を判定できるようにしている。`imports` を `pkgs` で条件分岐すると `pkgs` の解決が config の評価を要求して循環するため、プラットフォームの判定はこの `specialArgs` に寄せている。

`perSystem` には `devShells`、`treefmt` (nixfmt)、`pre-commit` (actionlint、deadnix、statix) を定義する。

## Determinate Nix と FlakeHub

Nix の配布は両 OS とも Determinate Nix で、`modules/darwin/determinate.nix` と `modules/nixos/determinate.nix` が flake input の `determinate` モジュールを import する。FlakeHub の substituter、lazy-trees、並列評価、Determinate Nixd による自動 GC などの最適化と、OS ごとの構成方法は [determinate-nix.md](determinate-nix.md) にまとめている。

nixpkgs の input は FlakeHub の rolling チャンネル (`https://flakehub.com/f/NixOS/nixpkgs/0.1`) を指す。`nix-darwin`、`home-manager`、`agenix`、`neovim`、`nix-index-database`、`secure-enclave-key`、`llm-agents` は `github:` 追従のままにしている。これらは活発に開発されているため、FlakeHub が公開するリリースが rolling nixpkgs より遅れて互換性を失うことがある。

## hosts/

マシンごとのホスト固有設定を置く場所である。`hostPlatform`、`hostName`、`my.primaryUser`、`stateVersion`、ユーザーアカウントなど、そのホストに紐づく情報だけを持つ。新しいマシンを追加するときは `hosts/<hostname>.nix` を作成し、`flake.nix` の対応する構成にエントリーを追加する。`my.primaryUser` は `modules/common.nix` が定義するオプションで、home-manager へ割り当てるユーザー名を OS に依存せず参照するために使う。

## modules/

システムレベルの設定を責務ごとのファイルに分割している。直下のファイルは全プラットフォーム共通で、`darwin/` と `nixos/` は OS 固有である。

### modules/ 直下の共通モジュール

- `common.nix` は unfree パッケージの許可、タイムゾーン、`my.primaryUser` オプションを定義する
- `environment.nix` は `environment.shells` に bashInteractive を設定する
- `fonts.nix` は JetBrainsMono Nerd Font をインストールする
- `llm-agents.nix` は `inputs.llm-agents` から grok、dsh を引いて systemPackages へ入れる
- `neovim-overlay.nix` は neovim-nightly-overlay を `nixpkgs.overlays` に追加し、`pkgs.neovim-unwrapped` を nightly ビルドに差し替える
- `tailscale.nix` は `services.tailscale` を有効にする。Tailnet へのログインは `sudo tailscale up` で行い、認証のための Tailscale キーは管理しない
- `home-manager.nix` は `isDarwin` に応じて home-manager の darwin / nixos モジュールを import し、`useGlobalPkgs`、`backupFileExtension`、`extraSpecialArgs` と `my.primaryUser` のユーザー割り当てを共通化する。`useUserPackages` は NixOS のときだけ有効にする

### modules/darwin

macOS 固有の設定を責務単位に分割している。

- `determinate.nix` は Determinate Nix の nix-darwin モジュールを import し、`determinateNix.enable = true` で有効にして自動 GC の方針を宣言する
- `environment.nix` は `environment.pathsToLink` に `/Applications` を加える
- `security.nix` は Application Firewall、Touch ID による sudo 認証、Caps Lock の Control へのリマップを設定する
- `system-defaults.nix` は `system.defaults.*` (NSGlobalDomain、dock、finder、trackpad、menuExtraClock) を設定する
- `tailscale.nix` は `overrideLocalDns` で MagicDNS に必要なローカル DNS の上書きだけを macOS 向けに加える

### modules/nixos

NixOS 固有の設定を責務単位に分割している。

- `agenix.nix` は agenix の NixOS モジュールを import し、システムサービスの秘密情報を `~/.config/agenix/age.agekey` で復号する
- `determinate.nix` は Determinate Nix の NixOS モジュールを import する
- `boot.nix` は systemd-boot を設定する
- `docker.nix` は rootless の `virtualisation.docker` を有効にする。dockerd は systemd のユーザーサービスとして動き、`$XDG_RUNTIME_DIR/docker.sock` で待ち受ける
- `grok.nix` は `/etc/grok/managed_config.toml` を書き、Grok のクライアントに leader への接続、linked worktree、自動更新の無効化を既定値として与える。詳細は [grok-leader.md](grok-leader.md) を参照する
- `home-manager.nix` は home-manager の activation をユーザーマネージャより先に走らせる。activation が `~/.config/systemd/user` のリンクを新しい generation に向け直すより前にユーザーマネージャがユニットを読むと、起動時は前の generation のユニットが動くためである
- `networking.nix` は NetworkManager とブリッジ (`br0`) と Wi-Fi (`Starlink`) のプロファイル、ECHONET lite 用の UDP 3610 番の開放を設定する。Wi-Fi の PSK は agenix で復号した値を `environmentFiles` から環境変数として渡す
- `nix.nix` は `nix.settings` (experimental-features、trusted-users) と `nix.optimise.automatic` を設定する。GC は Determinate Nixd が行うため `nix.gc.automatic` は設定しない
- `openssh.nix` は公開鍵認証のみの SSH サーバーを有効にする
- `power.nix` は amd-pstate を passive モードにして governor を schedutil にする。schedutil はスケジューラの使用率に応じて周波数を要求するため、軽負荷時の発熱を抑えられる
- `tailscale.nix` は Tailscale の UDP 41641 番を開放し、待ち受け中の UDP ソケットへの受信を許し、IPv6 の一時アドレスを無効にする。Rex の内蔵 Tailscale は起動ごとにポートを変えるので、41641 番だけでは同一 LAN 上の直通を維持できない。Tailscale Serve で Grok の ACP WebSocket サーバーを tailnet の HTTPS 443 番に公開し、`tailscale0` の TCP 443 番を開放する。詳細は [grok-acp.md](grok-acp.md) を参照する
- `zram.nix` はディスクのスワップを持たない構成で、RAM を zstd で圧縮して使う zram スワップを有効にする。上限は RAM の 50% にする

## home/

home-manager によるユーザー環境である。

### home/base

全プラットフォーム共通の設定を置く。`default.nix` は各モジュールと nix-index-database の home モジュールを import し、`home.stateVersion` を定義する。

- `options.nix` は `my.ssh.identityFile` と `my.git.signingKey` のオプションを定義する
- `agenix.nix` は agenix の home-manager モジュールを import し、復号用の age 鍵のパス、関連 CLI パッケージ、`environmentSecrets` の対応表から生成する `age.secrets` と Bash の export 処理を設定する
- `editor.nix` は Neovim nightly、LSP、プラグイン、エディタ設定を管理する。Linux の端末には表示サーバーも pbcopy も無いため、ヤンクは OSC 52 で端末へ直接送り、貼り付けは直前のヤンクを返す
- `locale.nix` は `LANG` を設定する
- `pi-swarm.nix` は flake input の `inputs.pi-swarm` を `~/.pi/agent/extensions/pi-swarm` にリンクし、Pi の `/swarm` コマンドを使えるようにする
- `programs.nix` は個別ツールの設定を束ねる。`programs/` には atuin、direnv、fzf、git、nh、ssh と CLI パッケージ一覧を置く
- `bash.nix` は Bash の設定を管理する。history は atuin が、Ctrl+G / Ctrl+W の fuzzy cd は fzf が担う

### home/darwin

macOS 固有の home-manager 設定を置く。`secure-enclave-key.nix` は secure-enclave-key の home-manager モジュールを import して Secure Enclave 内の鍵による Git の SSH 署名を行う。`nh.nix` は launchd が `nh clean` の各オプションを個別の引数として渡すように `ProgramArguments` を上書きする。

### home/linux

Linux 固有の home-manager 設定を置く。`docker.nix` は Docker CLI と buildx、compose を導入し、ログインシェルを経由しない対話シェルにも `DOCKER_HOST` を張る。`grok-leader.nix` は Grok の agent leader を systemd ユーザーサービスとして動かし続ける。`grok-acp.nix` は Grok の ACP WebSocket サーバーを systemd ユーザーサービスとして常駐させ、接続トークンを agenix で復号する。詳細は [grok-acp.md](grok-acp.md) を参照する。`rex.nix` は `inputs.rex` の home-manager モジュールを import し、tailnet のノードを有効にした個人用の Rex サーバーを systemd ユーザーサービスとして常駐させる。設定の詳細は [rex.md](rex.md) を参照する。

## OS ごとの差異

共通化したうえで残る差異は次のとおりである。共通の仕組みを直下に置き、差異だけを OS 固有のファイルに閉じ込めている。

| 関心 | macOS | NixOS | 置き場所 |
| --- | --- | --- | --- |
| Nix の配布 | Determinate の nix-darwin モジュールを `determinateNix.enable = true` で有効にする。nix-darwin に nix.conf を管理させない | Determinate の NixOS モジュール。`nix.package` を差し替え、nix.conf を nix.custom.conf へリダイレクトする | `modules/darwin/determinate.nix`、`modules/nixos/determinate.nix` |
| Nix の設定 | Determinate Nixd に任せる。自動 GC を明示する | `nix.settings` と `nix.optimise.automatic` | `modules/darwin/determinate.nix`、`modules/nixos/nix.nix` |
| コンテナ | 導入しない | rootless の `virtualisation.docker` を systemd のユーザーサービスとして動かす | `modules/nixos/docker.nix`、`home/linux/docker.nix` |
| ファイアウォール | Application Firewall で受信を遮断する | ECHONET lite 用に UDP 3610 を、Tailscale 用に UDP 41641 を開放し、待ち受け中の UDP ソケットへの受信も許す | `modules/darwin/security.nix`、`modules/nixos/networking.nix`、`modules/nixos/tailscale.nix` |
| Tailnet | `overrideLocalDns` で MagicDNS 用にローカル DNS を上書きする | ローカル DNS はそのまま使い、UDP 41641 と待ち受け中の UDP ソケットを通し、IPv6 の一時アドレスを止める | `modules/tailscale.nix`、`modules/darwin/tailscale.nix`、`modules/nixos/tailscale.nix` |
| 電源管理 | なし | Ryzen の deep c-state を無効化してネットワークの切断を防ぎ、amd-pstate を passive モードにして schedutil で周波数を制御する | `modules/nixos/power.nix`、`hosts/nixos.nix` |
| 認証 | Touch ID による sudo、Caps Lock のリマップ | 公開鍵認証のみの SSH | `modules/darwin/security.nix`、`modules/nixos/openssh.nix` |
| ユーザー | `system.primaryUser` と `/Users/<user>` | uid 1000、isNormalUser、extraGroups | `hosts/` |
| Git の署名鍵 | `~/.ssh/id_enclave_key` (Secure Enclave) | `~/.ssh/id_ed25519_signing` | `home/darwin/default.nix`、`home/linux/default.nix` |
| Grok の agent leader | なし | systemd ユーザーサービスで常駐させ、クライアントは `use_leader = true` で接続する | `home/linux/grok-leader.nix`、`modules/nixos/grok.nix` |
| Grok の ACP サーバー | なし | systemd ユーザーサービスで常駐させ、Tailscale Serve で tailnet の HTTPS 443 番から loopback の 2419 番へ転送する | `home/linux/grok-acp.nix`、`modules/nixos/tailscale.nix` |
| Rex | なし | home-manager のモジュールで導入し、tailnet のノードを有効にした個人用サーバーを systemd ユーザーサービスで常駐させる | `home/linux/rex.nix` |
| フォント、シェル、Neovim overlay、llm-agents | 共通 | 共通 | `modules/` 直下 |

## CI

`.github/workflows/ci.yml` は `DeterminateSystems/ci` の reusable workflow を `visibility: public` で呼び、FlakeHub Cache を使った評価とビルドを行う。`.github/workflows/auto-merge.yml` は dependabot の PR を自動マージし、`.github/dependabot.yml` は flake inputs をグループ化して毎日更新する。
