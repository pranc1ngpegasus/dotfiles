{ pkgs, ... }:
let
  # Tailscale Serve の設定には tailnet へのログインが必要なので、バックエンドが
  # Running になるまで待ってから公開する。
  waitForTailscale = pkgs.writeShellScript "wait-for-tailscale" ''
    set -u

    tailscale=${pkgs.tailscale}/bin/tailscale
    jq=${pkgs.jq}/bin/jq
    sleep=${pkgs.coreutils}/bin/sleep
    seq=${pkgs.coreutils}/bin/seq

    for _ in $("$seq" 1 60); do
      state="$("$tailscale" status --json 2>/dev/null | "$jq" -r '.BackendState // empty' 2>/dev/null || true)"
      if [ "$state" = "Running" ]; then
        exit 0
      fi
      "$sleep" 2
    done

    echo "tailscaled did not reach Running; not publishing the Grok ACP server" >&2
    exit 1
  '';
in
{
  # 直通の受け口を開けないと、ピアからの disco ping が届かず、同一 LAN 上の
  # ピアでも DERP 中継に落ちやすい。
  services.tailscale.openFirewall = true;

  networking = {
    firewall = {
      # Rex の内蔵 Tailscale は起動のたびに UDP ポートを選び直すので、固定ポート
      # では受け口を開けない。待ち受け中の UDP ソケットへ届いたパケットだけを通し、
      # 同一 LAN 上の disco ping が落ちないようにする。--nowildcard は
      # 0.0.0.0 と :: に bind したソケットも対象に含める指定である。
      extraCommands = ''
        ip46tables -A nixos-fw -p udp -m socket --nowildcard -j nixos-fw-accept
      '';

      # tailnet の HTTPS 443 番を loopback の 2419 番で待ち受ける Grok の ACP
      # WebSocket サーバーへ転送する。入口は tailscale0 にだけ開ける。
      interfaces.tailscale0.allowedTCPPorts = [ 443 ];
    };

    # IPv6 の一時アドレスが入れ替わるたびに、magicsock は新しいエンドポイントを
    # 広告し直し、経路を選び直す。広告するアドレスを EUI-64 の 1 個に固定して
    # 候補の入れ替わりを止める。IPv6 そのものは無効にしない。
    tempAddresses = "disabled";
  };

  systemd.services.tailscale-serve-grok-acp = {
    description = "Publish the Grok ACP WebSocket server to the tailnet";
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      Restart = "on-failure";
      RestartSec = 10;
      ExecStartPre = "${waitForTailscale}";
      ExecStart = "${pkgs.tailscale}/bin/tailscale serve --bg --https=443 2419";
    };
  };
}
