{ inputs, ... }:
{
  # pi-swarm は Pi のパッケージとして配布されているため、拡張機能の自動検出対象である
  # ~/.pi/agent/extensions/ にリポジトリのソースをリンクする。
  home.file.".pi/agent/extensions/pi-swarm".source = inputs.pi-swarm;
}
