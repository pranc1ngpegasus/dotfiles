{
  # このホストはディスクのスワップを持たない (hosts/nixos/hardware.nix の
  # swapDevices = []) ため、メモリが尽きる前に退避先を用意する。zram は RAM の
  # 一部を zstd で圧縮してスワップに見せるので、ディスク I/O を伴わずに済む。
  # RAM の 25% に抑えるのは、圧縮済みページを抱え込んで常駐メモリを圧迫しないため。
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 25;
  };

  # zram への退避はディスクより速いが、ページ追い出しのコストはゼロではない。
  # swappiness を下げ、ページキャッシュを残したまま必要なときだけスワップさせる。
  boot.kernel.sysctl."vm.swappiness" = 10;
}
