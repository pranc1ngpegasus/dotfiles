# AGENTS.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.
このファイルはコーディングエージェントのためのクイックリファレンスです。詳細はdocs/を参照してください。

## Overview

Nix Flakes ベースの dotfiles リポジトリ。macOS (aarch64-darwin) は nix-darwin で、NixOS (x86_64-linux) は NixOS モジュールで構成し、どちらも home-manager でユーザー環境を管理する。全プラットフォーム共通の設定は `modules/` 直下と `home/base/` に置き、OS 固有の設定だけを `modules/darwin`、`modules/nixos`、`home/darwin`、`home/linux` に分ける。

## Build Commands

```bash
# flake.lock の更新
nix flake update

# macOS: ビルドのみ / 適用
darwin-rebuild build --flake .#M4MacBookAir
darwin-rebuild switch --flake .#M4MacBookAir

# NixOS: ビルドのみ / 適用
nixos-rebuild build --flake .#nixos
sudo nixos-rebuild switch --flake .#nixos

# Nix コードのフォーマット
nix fmt
```

## Architecture

エントリーポイントは `flake.nix` で、主要な構成要素は以下の 4 層になっている。

- `flake.nix` は inputs と `darwinConfigurations`、`nixosConfigurations`、`perSystem` (devShell、treefmt、pre-commit) を定義する。各構成には `specialArgs` で `inputs` と `isDarwin` を渡す
- `hosts/` はホスト固有の設定 (hostPlatform、hostName、`my.primaryUser`、ユーザーアカウント) を置く場所である
- `modules/` はシステム設定をまとめる場所で、直下が全プラットフォーム共通、`darwin/` と `nixos/` が OS 固有である
- `home/` は home-manager によるユーザー環境で、`base/` が全プラットフォーム共通、`darwin/` と `linux/` が OS 固有である

詳細は [docs/architecture.md](docs/architecture.md) を参照。

## Key Design Decisions

- nixpkgs は FlakeHub の rolling チャンネル (`https://flakehub.com/f/NixOS/nixpkgs/0.1`) を追従している
- Nix の配布は両 OS とも Determinate Nix を使い、flake input の `determinate` モジュールで宣言的に構成する。詳細は [docs/determinate-nix.md](docs/determinate-nix.md) を参照
- Neovim nightly は neovim-nightly-overlay 経由で取得し、`modules/neovim-overlay.nix` の overlay で `pkgs.neovim-unwrapped` を nightly ビルドに差し替えている
- GitHub への認証は `gh auth git-credential` による HTTPS 認証を使う。macOS の Git 署名は secure-enclave-key で Secure Enclave 内の鍵を使って行い、秘密鍵をディスクに置かない
- NixOS の Wi-Fi 接続は NetworkManager の宣言的プロファイルで管理し、PSK は agenix で暗号化した `secrets/wifi-psk.age` に置く。詳細は [docs/agenix.md](docs/agenix.md) を参照する
- コンテナ実行環境は NixOS でのみ rootless の Docker を使う。`modules/nixos/docker.nix` が `virtualisation.docker.rootless` を有効にし、CLI と buildx、compose は `home/linux/docker.nix` で導入する
- CLI パッケージ一覧は `home/base/programs/packages.nix` に集約している (LSP など editor 用のパッケージは `home/base/editor.nix` に置く)
- Obsidian Headless は NixOS で systemd ユーザーサービスとして常駐させ、`ob sync --continuous` で vault を同期し続ける。詳細は [docs/obsidian-headless.md](docs/obsidian-headless.md) を参照
- Grok の agent leader は NixOS で systemd ユーザーサービスとして常駐させ、`--no-exit-on-disconnect` と `--no-auto-update` を付けて起動する。`/etc/grok/managed_config.toml` でクライアントを `use_leader = true`、`worktree_type = "linked"`、`auto_update = false` に揃える。詳細は [docs/grok-leader.md](docs/grok-leader.md) を参照
- Grok の ACP WebSocket サーバーは NixOS で systemd ユーザーサービスとして常駐させ、`grok agent --no-leader serve --bind 127.0.0.1:2419` で待ち受ける。接続トークンは agenix の `secrets/grok-acp-secret.age` に置き、Tailscale Serve が tailnet の HTTPS 443 番から loopback の 2419 番へ転送する。詳細は [docs/grok-acp.md](docs/grok-acp.md) を参照
- Rex は home-manager のモジュールで導入し、個人用のサーバーを systemd ユーザーサービスとして常駐させる。クライアントは SSH 経由で接続する。詳細は [docs/rex.md](docs/rex.md) を参照
- Pi の拡張機能 pi-swarm は flake input で取得し、home-manager が `~/.pi/agent/extensions/pi-swarm` へリンクする
- Nix コードのフォーマットには nixfmt を使用している

## Conventions

- Nix モジュールを追加したら、対応する `default.nix` の imports にも追加する
- ホスト固有の設定は `hosts/<hostname>.nix` に配置し、`flake.nix` の対応する構成にエントリーを追加する
- 全プラットフォーム共通の設定は `modules/` 直下または `home/base/` に、OS 固有の設定は `modules/<os>/` または `home/<os>/` に配置する
- 1 つの設定しか持たないディレクトリは作らず、関心ごとをファイルとして並べる
- モジュールの `imports` を `pkgs` で条件分岐すると評価が循環するため、OS の判定には `specialArgs` の `isDarwin` を使う
- `flake.lock` は VCS で管理し、更新時は差分をコミットする

## Writing Rules

ドキュメントやコメントを書くときは以下のルールを守ること。

- 日本語として自然な文章で書く。体言止めや電報的な箇条書きは避け、述語のある文にする
- Markdown の太字強調 (`**...**`) は使わない。強調が必要な場合はバッククォートやそのままの表現で十分に伝わるよう工夫する
- 図を描きたいときは ASCII art ではなく mermaid を使う
