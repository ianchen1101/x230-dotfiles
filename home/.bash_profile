#
# ~/.bash_profile
#

[[ -f ~/.bashrc ]] && . ~/.bashrc

# Auto-start Hyprland after (auto-)login on tty1.
# Exiting Hyprland drops back to this shell; type start-hyprland to start it again.
if [ -z "$WAYLAND_DISPLAY" ] && [ "$XDG_VTNR" = 1 ]; then
    start-hyprland
fi
