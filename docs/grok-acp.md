# Grok の ACP サーバーを tailnet に公開する

`grok agent serve` は ACP (Agent Client Protocol) を WebSocket で提供する。`home/linux/grok-acp.nix` はこのサーバーを systemd ユーザーサービス `grok-acp.service` として常駐させ、`modules/nixos/tailscale.nix` が Tailscale Serve で tailnet に公開する。tailnet につながったマシンの ACP クライアントから、NixOS ホスト上の agent を遠隔で操作できる。

## 構成

```mermaid
flowchart LR
  client["ACP クライアント"] -->|"wss://nixos.tail9103a.ts.net/ws?server-key=..."| serve["Tailscale Serve<br>nixos.tail9103a.ts.net:443"]
  serve -->|127.0.0.1:2419| agent["grok agent --no-leader serve"]
  ollama["age.secrets.ollama-api-key"] --> agent
  token["age.secrets.grok-acp-secret"] --> agent
```

`grok-acp.service` は `grok agent --no-leader serve --bind 127.0.0.1:2419` を起動する。待ち受けるのは loopback だけなので、ホストの外から届く入口は Tailscale Serve に限られる。

`--leader` を付けると `serve` は既存の leader へ接続する側になり、待ち受けを開かない。`/etc/grok/managed_config.toml` が leader を既定にしていても確実に独立した agent を立てるため、`--no-leader` を明示する。この ACP サーバーは自分の中に agent プロセスを持ち、`grok-leader.service` の leader とは別に動く。

`modules/nixos/tailscale.nix` の `tailscale-serve-grok-acp.service` は、`tailscaled` のバックエンドが `Running` になるのを待ってから `tailscale serve --bg --https=443 2419` を実行する。Tailscale Serve は tailnet の HTTPS 443 番を loopback の 2419 番へ転送し、公開先は tailnet の中だけである。Funnel は有効にしていないので、tailnet に参加していないマシンからは届かない。ファイアウォールも `tailscale0` の TCP 443 番だけを開ける。

## 接続トークン

サーバーは接続時に `server-key` の値を要求し、`GROK_AGENT_SECRET` と照合する。`home/linux/grok-acp.nix` は agenix の `grok-acp-secret` を `$XDG_RUNTIME_DIR/agenix/grok-acp-secret` に復号し、起動スクリプトがそのファイルから環境変数へ読む。`secrets/grok-acp-secret.age` は Mac と NixOS の両方の鍵で暗号化している。

NixOS ホストでトークンを取り出す。

```bash
cat "$XDG_RUNTIME_DIR/agenix/grok-acp-secret"
```

接続 URL は次の形になる。

```text
wss://nixos.tail9103a.ts.net/ws?server-key=<token>
```

トークンが無い接続や値が違う接続はサーバーが拒否する。

## 推論の認証情報

セッションの推論はこのサービスの中で動く agent が実行する。そのため起動スクリプトは leader と同じく `OLLAMA_API_KEY` を agenix の `ollama-api-key` から環境変数へ渡す。`Unit.After` と `Unit.Wants` に `agenix.service` を指定しているのは、秘密情報のマウントが終わる前にキーを読まないようにするためである。

## リソースの上限

`grok-acp.slice` は `grok-leader.slice` と同じ上限を持つ。`MemoryHigh=40G` で回収を強め、`MemoryMax=48G` を超えたプロセスを OOM killer の対象にし、`TasksMax=4096` でタスク数を抑える。

## 権限の扱い

セッションは既定で ask モードになり、ツールの実行前に承認を求める。ACP クライアントが承認プロンプトを表示して答えるか、セッションごとに `_meta.yoloMode` を渡して承認を省略する。`_meta.yoloMode` を渡したセッションはツールを確認なしで実行するので、信頼できるクライアントだけが使う。

## 操作

サービスと公開の状態を確認する。

```bash
systemctl --user status grok-acp
journalctl --user -u grok-acp
systemctl status tailscale-serve-grok-acp
tailscale serve status
```

`tailscale-serve-grok-acp.service` はシステムサービスの oneshot で、tailnet へのログインが済んでいなければ 10 秒おきに再試行する。

## 変更を反映する

リポジトリのルートで次を実行する。

```bash
sudo nixos-rebuild switch --flake .#nixos
```

`grok` のパッケージを更新しても、動いているサーバーは古いバイナリのままである。新しいバイナリに切り替えるには次を実行する。接続中の ACP セッションは切れる。

```bash
systemctl --user restart grok-acp
```

## ポートを変える

待ち受けポートを変えるときは、`home/linux/grok-acp.nix` の `--bind 127.0.0.1:2419` と `modules/nixos/tailscale.nix` の `2419` を合わせて変更する。片方だけを変えると Tailscale Serve の転送先がずれて接続できなくなる。

## 対象外

macOS のホストには `grok-acp.service` も Tailscale Serve の公開も置いていない。ACP サーバーは NixOS のユーザーサービスとしてのみ動かす。
