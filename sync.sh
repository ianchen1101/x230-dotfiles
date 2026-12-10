#!/bin/bash
# Copies this machine's current settings (the list in files.txt) into the repo, plus the package lists.
# Nothing outside the repo is changed. Then `git status` / `git diff` show what changed since the last
# backup; commit and push to save it.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

entries=() excludes=()
while IFS= read -r line; do
	case $line in
	'' | '#'*) ;;
	'!'*) excludes+=(--exclude="${line#!}") ;;
	*) entries+=("$line") ;;
	esac
done <files.txt

rm -rf home system reference
mkdir -p home system reference packages
missing=0
for e in "${entries[@]}"; do
	case $e in
	'~/'*)
		rel=${e#'~/'}
		if [[ ! -e $HOME/$rel && ! -L $HOME/$rel ]]; then echo "missing: $e" >&2; missing=1; continue; fi
		tar -C "$HOME" "${excludes[@]}" -cf - "$rel" | tar -C home -xf -
		;;
	/* | '?/'*)
		rel=${e#'?'}
		rel=${rel#/}
		dest=system
		[[ $e == '?'* ]] && dest=reference
		if ! sudo test -e "/$rel"; then echo "missing: $e" >&2; missing=1; continue; fi
		sudo tar -C / "${excludes[@]}" -cf - "$rel" | tar -C "$dest" --no-same-owner -xf -
		;;
	*) echo "files.txt: cannot read line: $e" >&2; exit 1 ;;
	esac
done

# GTK theme, icons, dark mode (the only dconf settings this desktop uses)
dconf dump / >dconf.ini

# packages: official repos, self-built/AUR, Flatpak apps
pacman -Qqen >packages/pacman.txt
pacman -Qqem >packages/aur.txt
flatpak list --app --columns=application,installation >packages/flatpak.txt

echo "synced into $(pwd)$([[ $missing == 1 ]] && echo ' (some listed paths are missing, see above)')"
echo "next: git status, then git add -A && git commit && git push"
