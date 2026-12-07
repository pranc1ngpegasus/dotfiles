{
  inputs,
  ...
}:
{
  imports = [ inputs.rex.homeManagerModules.default ];

  # 個人用のサーバーを systemd のユーザーサービスとして常駐させる。ログアウト後も
  # 動かし続けるには linger が要る。これは modules/nixos/docker.nix が同じユーザー
  # に対して有効にしている。
  services.rex.enable = true;
}
