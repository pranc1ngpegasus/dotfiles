{
  # 再起動をまたいで残った /tmp のロックやソケットを持ち越さない。
  boot.tmp.cleanOnBoot = true;

  # systemd の既定 tmp.conf は /tmp を 10 日、/var/tmp を 30 日保持する。
  # 同じ名前のファイルで置き換え、どちらも 5 日にする。
  environment.etc."tmpfiles.d/tmp.conf".text = ''
    q /tmp 1777 root root 5d
    q /var/tmp 1777 root root 5d
  '';
}
