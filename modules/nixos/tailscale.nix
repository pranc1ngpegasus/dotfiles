_: {
  # 直通の受け口を開けないと、ピアからの disco ping が届かず、同一 LAN 上の
  # ピアでも DERP 中継に落ちやすい。
  services.tailscale.openFirewall = true;

  # Rex の内蔵 Tailscale は起動のたびに UDP ポートを選び直すので、固定ポート
  # では受け口を開けない。待ち受け中の UDP ソケットへ届いたパケットだけを通し、
  # 同一 LAN 上の disco ping が落ちないようにする。--nowildcard は
  # 0.0.0.0 と :: に bind したソケットも対象に含める指定である。
  networking.firewall.extraCommands = ''
    ip46tables -A nixos-fw -p udp -m socket --nowildcard -j nixos-fw-accept
  '';

  # IPv6 の一時アドレスが入れ替わるたびに、magicsock は新しいエンドポイントを
  # 広告し直し、経路を選び直す。広告するアドレスを EUI-64 の 1 個に固定して
  # 候補の入れ替わりを止める。IPv6 そのものは無効にしない。
  networking.tempAddresses = "disabled";
}
