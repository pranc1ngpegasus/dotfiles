{ config, ... }:
{
  # linger で起動するユーザーマネージャは ~/.config/systemd/user のユニットを
  # 読んでから default.target を起動する。home-manager の activation がその
  # ディレクトリを新しい generation に向け直すのは読み込みの後なので、起動時は
  # 前の generation のユニットが使われる。activation を先に済ませて世代を揃える。
  # systemd のユーザーサービスに依存するため、macOS ではなく NixOS 側に置く。
  systemd.services."home-manager-${config.my.primaryUser}" = {
    before = [ "user@${toString config.users.users.${config.my.primaryUser}.uid}.service" ];
  };
}
