{
  # Grok 2.x は起動時に動的リンクの Node ランタイムを展開し、それを自分で
  # 実行する。NixOS の既定のローダ (stub-ld) はそのようなバイナリを動かせない
  # ため、nix-ld をローダとして据えて一般的な共有ライブラリを解決できるようにする。
  programs.nix-ld.enable = true;
}
