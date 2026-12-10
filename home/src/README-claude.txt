hyprbars (window title bars with the three dots) — set up by Claude on 2026-12-08

Source:  ~/src/hyprland-plugins  (official https://github.com/hyprwm/hyprland-plugins)
Plugin:  ~/.local/share/hyprland-plugins/hyprbars.so  (loaded from ~/.config/hypr/hyprland.lua, USER_ADDITIONS block)
Built for Hyprland 0.57.2 (Hyprland commit 11cbc6c5) using plugin commit 2e03a09a (pinned in hyprpm.toml).

After Hyprland is updated the dots disappear until the plugin is rebuilt (the desktop keeps working):

  cd ~/src/hyprland-plugins
  git fetch
  hyprctl version            # note the Hyprland commit
  grep -n "<that commit>" hyprpm.toml   # the second hash on that line is the plugin commit to use
  git checkout <plugin commit>
  make -C hyprbars clean all
  cp hyprbars/hyprbars.so ~/.local/share/hyprland-plugins/
  hyprctl reload
