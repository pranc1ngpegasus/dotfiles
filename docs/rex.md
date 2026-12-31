# Rex を NixOS でヘッドレスに動かす

Rex はターミナルマルチプレクサで、サーバーとクライアントに分かれている。NixOS ホストではサーバーだけを常駐させ、クライアントは手元の Mac から接続する。この構成ではホストのデスクトップやクライアントアプリを開かずに済む。

## 構成

```mermaid
flowchart LR
  mac["Mac の rex"] -->|ssh://nixos.local| sshd["sshd"]
  sshd --> sock["/run/user/1000/rex/server.sock"]
  unit["rex.service (user)"] --> sock
  sock --> server["rex server run"]
  server --> progs["セッションのプロセス"]
```

`flake.nix` の `rex` input がビルド済みのバイナリを提供する。`home/linux/rex.nix` は home-manager の `programs.rex` と `services.rex` を有効にし、`rex` コマンドと `rex.service` を定義する。

## サーバーのモード

Rex のサーバーは個人用、共有用、ログイン用の 3 つに分かれる。このホストは 1 人で使うので個人用を選んでいる。

| モード | 動くユーザー | 向く用途 |
| --- | --- | --- |
| 個人用 | 自分のアカウント | 1 人が使う |
| 共有用 | `rex` システムアカウント | 数人で 1 アカウントを共有する |
| ログイン用 | root、その後は各アカウント | 複数人がそれぞれ自分のアカウントで使う |

個人用のサーバーは `$XDG_RUNTIME_DIR/rex/server.sock` で待ち受ける。`rex ls` のようなコマンドは同じソケットに接続するので、サービスが動いていればそのまま使える。`services.rex.enable` が有効なときは home-manager が `rex.service` を `default.target` に所属させ、systemd がプロセスを監視し、落ちたら 5 秒後に起動し直す。

`systemctl --user` の代わりに `rex server status` で待ち受けとバージョンを確認でき、`rex server stop` でサービスが動かしているサーバーを止められる。`journalctl --user -u rex` で systemd のログを読む。

セッションのシェルはログインシェルとして起動するので、`/etc/profiles/per-user/<user>/bin` を含む通常の `PATH` が入る。`git` や `nvim` のような home-manager のパッケージはセッションの中からそのまま呼べる。

## ログインしていない間も動かす

ユーザーサービスは通常、ログインセッションが終わると止まる。`users.users.<user>.linger` を有効にすると、ログアウト後もユーザーマネージャが動き続ける。このリポジトリは `modules/nixos/docker.nix` で同じユーザーに linger を有効にしているので、Rex のために追加の設定は要らない。

linger が無効だと、home-manager の activation が切り替えのたびに警告を出す。警告が出たら `loginctl enable-linger` を実行する。

起動時は、ユーザーマネージャが home-manager の activation を待ってから立ち上がる。`modules/nixos/home-manager.nix` が `home-manager-<user>.service` に `Before=user@<uid>.service` を設定しているためで、`rex.service` は現在の generation のユニットから起動し、`--tailscale` が付く。

## tailnet から届くようにする

Rex のサーバーは自前の Tailscale ノードを内蔵しており、システムの `tailscaled` を使わない。`home/linux/rex.nix` は `services.rex.tailscale.enable` を有効にしているので、モジュールは ExecStart に `--tailscale` と `--tailscale-hostname rex-nixos` を渡す。内蔵ノードは起動のたびに UDP ポートを選び直す。`modules/nixos/tailscale.nix` は、待ち受け中の UDP ソケットへ届いたパケットをファイアウォールで通す。これがないと、同一 LAN 上のピアからの disco ping が落ち、直通の代わりに DERP 中継へ倒れやすい。

tailnet は起動フラグの一部なので、サーバーが再起動しても有効なまま残る。逆に、動いているサーバーに `rex server tailscale on` を実行して有効にした分は、サーバーが止まると失われる。

サーバーは登録済みの識別情報を `~/.local/state/rex/tsnet/` に保存する。最初の 1 回だけサインインが必要で、そのリンクは `rex server status` か `rex server logs` に表示される。2 回目以降の起動は何もしなくてよい。

## クライアントからの接続

Rex のサーバーは Unix ソケットのほかに、tailnet が有効なときは HTTPS でも待ち受ける。tailnet の外から使うには SSH 経由で接続する。SSH は既にある鍵を使い、sshd だけがネットワークに口を開けるので、公開するポートを増やさずに済む。

```bash
# 接続先の rex が動くことを確認する
ssh nixos.local rex version

# ls を実行する
rex -S ssh://nixos.local ls

# ホストとして保存する
rex hosts add nixos ssh://nixos.local
rex -S nixos ls
```

`ssh://` の後にソケットを書かない場合、Rex はリモートの SSH ユーザーの個人用サーバーに接続し、動いていなければ起動する。このホストには `services.rex.enable` でサーバーが常駐しているので、そのサーバーがそのまま使われる。

SSH 接続のたびに、Rex は `ssh` に `sh -c` で包んだコマンドを渡す。プロファイルを読まないため、`rex` は非対話シェルの `PATH` か `~/.local/bin` に必要である。

```bash
sh -c 'rex server start --json'
```

`nixos-rebuild switch` は home-manager のパッケージを `/etc/profiles/per-user/<user>/bin` に置く。`/etc/pam/environment` の `PATH` にはこのディレクトリが含まれるので、非対話の SSH セッションでも `rex` が見つかる。`rex` が見つからない場合、接続は「rex was not found on ...」というエラーで終わる。

`ssh://` の接続先は `modules/nixos/openssh.nix` の公開鍵認証で通る。このホストが登録しているのは Mac の Secure Enclave にある鍵 1 つだけなので、接続のたびに Mac で鍵の使用を承認する。初回は `ssh nixos.local` を端末で一度実行し、ホスト鍵を `~/.ssh/known_hosts` に入れておく。Rex は SSH をバッチモードで動かすため、ホスト鍵の確認を求められた時点で失敗する。

tailnet につながっているマシンなら、SSH を使わずにサーバーのアドレスへ直接接続できる。

```bash
rex --server rex-nixos.tail9103a.ts.net ls
```

この経路は tailnet の MagicDNS と HTTPS 証明書が有効なときにだけ通る。どちらも Tailscale の管理画面で tailnet ごとに有効にする。

## 端末種別

Rex の端末は `xterm-rex` という端末種別を使う。モジュールは `~/.terminfo` にその定義を書き、`TERMINFO_DIRS` をサービスの環境に設定する。これでサーバーが起動する vim や less などのプログラムが定義を見つけられる。

`~/.ssh/config` の先頭には、Rex の端末から SSH したときに `TERM` を `xterm-256color` に落とす Include が入る。`programs.ssh.includes` が指す 2 つのファイルがそれで、`~/.config/rex/ssh_config` は `rex terminfo host install` で記録したホストをそのまま通す。`home/base/programs/ssh.nix` が `programs.ssh.enable` を有効にしているので、ホスト側の設定を足さずにこの経路が成立する。

## 変更を反映する

リポジトリのルートで次を実行する。

```bash
sudo nixos-rebuild switch --flake .#nixos
```

home-manager の activation が `~/.config/systemd/user/rex.service` を配置し、`default.target` に属するユニットを起動する。ユニットは `X-SwitchMethod=keep-old` を持つので、パッケージを更新しても動いているサーバーは再起動しない。新しいバイナリに切り替えるには、セッションを閉じてよいときに次を実行する。

```bash
systemctl --user restart rex
```

再起動はそのサーバー上のすべてのセッションと、その中で動いているプログラムを終了させる。Rex はセッションとウィンドウ、ペインの構成を保存し、次の起動で同じラベルで復元する。プログラムの扱いは種類で変わる。再開に対応したものは同じ状態で戻り、それ以外は終了時のディレクトリでシェルとして戻る。詳細は Rex の session restore のページにある。

## バージョン

`flake.lock` はチャンネル URL ではなくリリースごとの URL を記録する。リポジトリのルートで `nix flake update rex` を実行すると、`stable` チャンネルの最新リリースに固定し直す。その後 `nixos-rebuild switch` で反映する。

## 使わない選択肢

共有用とログイン用のサーバーは root で動くため home-manager からは設定できず、NixOS モジュール `services.rex` を使う必要がある。このホストは 1 人で使うので、どちらも導入していない。複数人で使う必要が出たら `inputs.rex.nixosModules.default` を `modules/nixos` に import し、`services.rex.enable` か `services.rex.loginServer.enable` を選ぶ。両方は同時に有効にできない。
