{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  grok = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.grok;

  # セッションの推論は serve のプロセスで走るため、leader と同じく
  # OLLAMA_API_KEY をこの環境に渡す。接続トークンは ACP クライアントが
  # 接続時に提示する値で、サーバーは GROK_AGENT_SECRET と照合する。
  startServer = pkgs.writeShellScript "grok-acp" ''
    set -euo pipefail
    export OLLAMA_API_KEY="$(< ${config.age.secrets.ollama-api-key.path})"
    export GROK_AGENT_SECRET="$(< ${config.age.secrets.grok-acp-secret.path})"
    exec ${lib.getExe grok} agent --no-leader serve --bind 127.0.0.1:2419
  '';
in
{
  age.secrets.grok-acp-secret.file = ../../secrets/grok-acp-secret.age;

  # leader と同じく推論とサブエージェントを抱えるため、専用のスライスに
  # 分けてメモリとタスクの上限をこのサービスだけに掛ける。
  systemd.user.slices.grok-acp.Slice = {
    MemoryAccounting = true;
    MemoryHigh = "40G";
    MemoryMax = "48G";
    TasksAccounting = true;
    TasksMax = 4096;
  };

  systemd.user.services.grok-acp = {
    Unit = {
      Description = "Grok ACP WebSocket server";
      After = [ "agenix.service" ];
      Wants = [ "agenix.service" ];
    };
    Service = {
      Slice = "grok-acp.slice";
      ExecStart = startServer;
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
