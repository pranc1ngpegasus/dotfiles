{
  inputs,
  ...
}:
{
  imports = [ inputs.rex.homeManagerModules.default ];

  # 個人用のサーバーを systemd のユーザーサービスとして常駐させる。ログアウト後も
  # 動かし続けるには linger が要る。これは modules/nixos/docker.nix が同じユーザー
  # に対して有効にしている。
  services.rex = {
    enable = true;

    # tailnet はサーバーの起動フラグなので、再起動しても残る。実行中に
    # `rex server tailscale on` で有効にした分は、サーバーの停止で失われる。
    # hostname は tailnet 上のノード名で、変えると別のノードとして登録され、
    # サインインし直す必要がある。
    tailscale = {
      enable = true;
      hostname = "rex-nixos";
    };
  };
}
