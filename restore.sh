#!/bin/bash
# Puts the settings saved in this repo back onto this machine.
#   ./restore.sh             check only: lists every saved file that differs from the machine (changes nothing)
#   ./restore.sh --apply     copies the saved files into place (home files as you, system files as root),
#                            then reloads services, re-applies the Dux Shell patches and reloads Hyprland
#   ./restore.sh --packages  installs the packages in packages/ (pacman + Flatpak); see README for the rest
# To go back to an older version first: git checkout <commit> (see README), then --apply.
# Test run elsewhere: RESTORE_HOME=/tmp/h RESTORE_ROOT=/tmp/r ./restore.sh --apply (no sudo, no services).
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

H=${RESTORE_HOME:-$HOME}
R=${RESTORE_ROOT:-/}
R=${R%/}
test_mode=0
[[ $H != "$HOME" || -n $R ]] && test_mode=1
as_root() { if ((test_mode)); then "$@"; else sudo "$@"; fi; }

check() {
	local n=0 f t
	while IFS= read -r -d '' f; do
		t="$H/${f#home/}"
		if [[ -L $f ]]; then
			[[ -L $t && $(readlink "$f") == "$(readlink "$t")" ]] && continue
		elif [[ -f $t && ! -L $t ]] && cmp -s "$f" "$t"; then
			continue
		fi
		echo "differs: ~/${f#home/}"
		n=$((n + 1))
	done < <(find home \( -type f -o -type l \) -print0)
	while IFS= read -r -d '' f; do
		t="$R/${f#system/}"
		if [[ -L $f ]]; then
			[[ $(as_root readlink "$t" 2>/dev/null) == "$(readlink "$f")" ]] && continue
		elif as_root cmp -s "$f" "$t" 2>/dev/null; then
			continue
		fi
		echo "differs: /${f#system/}"
		n=$((n + 1))
	done < <(find system \( -type f -o -type l \) -print0)
	if ((n == 0)); then echo "everything matches the saved version"; else echo "$n file(s) differ"; fi
}

apply() {
	mkdir -p "$H"
	tar -C home -cf - . | tar -C "$H" --no-overwrite-dir -xf -
	[[ -d $H/.ssh ]] && chmod 700 "$H/.ssh" && chmod 600 "$H/.ssh/authorized_keys"
	if ((test_mode)); then
		mkdir -p "$R"
		tar -C system -cf - . | tar -C "$R" --no-overwrite-dir -xf -
		echo "test restore done into $H and $R"
		return
	fi
	local f
	for f in system/etc/sudoers.d/*; do
		[[ -e $f ]] || continue
		sudo visudo -cqf "$f" || { echo "$f is not a valid sudoers file; nothing was restored to /" >&2; exit 1; }
	done
	tar -C system --owner=0 --group=0 -cf - . | sudo tar -C / --no-overwrite-dir -xpf -
	sudo chmod 0440 /etc/sudoers.d/* 2>/dev/null || true
	sudo systemctl daemon-reload
	[[ -f /etc/systemd/system/claude-gpu-usage.service ]] && sudo systemctl enable --now claude-gpu-usage.service
	systemctl --user daemon-reload || true
	dconf load / <dconf.ini || true
	[[ -d /usr/share/icons/Papirus-Dark ]] && "$H/.local/bin/papirus-yellow-folders" >/dev/null || true
	[[ -x /usr/bin/dms ]] && "$H/.local/bin/dms-ui-patch" | grep -v "already patched" || true
	[[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]] && hyprctl reload >/dev/null || true
	echo "restored. Restart the shell (systemctl --user restart dms) or log out and in to see everything."
}

packages() {
	sudo pacman -S --needed - <packages/pacman.txt
	flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo
	local app inst
	while read -r app inst; do
		[[ -n $app ]] || continue
		flatpak install -y "--${inst:-user}" flathub "$app"
	done <packages/flatpak.txt
	echo "Not automatic (see README): AUR/self-built packages in packages/aur.txt, the hyprbars plugin build,"
	echo "Parsec's copy of the i965 video driver."
}

case ${1:-} in
'' | --check) check ;;
--apply) apply ;;
--packages) packages ;;
*) sed -n '2,8p' "$0" >&2; exit 2 ;;
esac
