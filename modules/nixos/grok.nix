{
  # Grok の CLI はユーザーの `~/.grok/config.toml` を読み書きするため、
  # その値を Nix で管理するとツールの保存と衝突する。`/etc/grok/managed_config.toml`
  # は Grok が編集しない配布用の層なので、既定値はこちらに置く。
  environment.etc."grok/managed_config.toml".text = ''
    [cli]
    use_leader = true
    worktree_type = "linked"
    auto_update = false
  '';
}
