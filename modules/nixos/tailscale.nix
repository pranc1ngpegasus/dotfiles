_: {
  # 直通の受け口を開けないと、ピアからの disco ping が届かず、同一 LAN 上の
  # ピアでも DERP 中継に落ちやすい。
  services.tailscale.openFirewall = true;

  # IPv6 の一時アドレスが入れ替わるたびに、magicsock は新しいエンドポイントを
  # 広告し直し、経路を選び直す。広告するアドレスを EUI-64 の 1 個に固定して
  # 候補の入れ替わりを止める。IPv6 そのものは無効にしない。
  networking.tempAddresses = "disabled";
}
