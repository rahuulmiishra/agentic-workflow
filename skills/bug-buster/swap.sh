#!/usr/bin/env bash
# Keeps copies of only the files Bug Buster touches, so "before" and "after" swap exactly our changes.
#   swap.sh track  <run> <repo> <path>   call before the first edit or creation of <path> (relative to <repo>)
#   swap.sh freeze <run> <repo>          save the current (fixed) version of every tracked file
#   swap.sh before <run> <repo>          put the original versions back (our changes removed)
#   swap.sh after  <run> <repo>          put the fixed versions back (our changes restored)
#   swap.sh diff   <run> <repo>          print our change: original -> fixed
set -euo pipefail
cmd=$1; run=$2; repo=$3; list="$run/files.txt"
touch "$list"

save() { # save <dir> <path>: copy repo file into <dir>, or mark it absent
  rm -f "$run/$1/$2.absent"
  if [ -e "$repo/$2" ]; then mkdir -p "$(dirname "$run/$1/$2")"; cp -p "$repo/$2" "$run/$1/$2"
  else mkdir -p "$(dirname "$run/$1/$2")"; rm -f "$run/$1/$2"; touch "$run/$1/$2.absent"; fi
}
put() { # put <dir> <path>: restore repo file from <dir>, or delete it if it was absent
  if [ -e "$run/$1/$2.absent" ]; then rm -f "$repo/$2"
  else mkdir -p "$(dirname "$repo/$2")"; cp -p "$run/$1/$2" "$repo/$2"; fi
}
each() { while IFS= read -r p; do [ -n "$p" ] && "$@" "$p"; done < "$list"; }

case $cmd in
  track)  p=$4; grep -qxF "$p" "$list" || { save orig "$p"; echo "$p" >> "$list"; } ;;
  freeze) [ -d "$run/orig" ] || { echo "nothing tracked" >&2; exit 4; }; each save fixed ;;
  before) [ -d "$run/orig" ] || { echo "nothing tracked" >&2; exit 4; }; each put orig; echo "before: original files restored" ;;
  after)  [ -d "$run/fixed" ] || { echo "run freeze first" >&2; exit 4; }; each put fixed; echo "after: fixed files restored" ;;
  diff)
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      a="orig/$p"; b="fixed/$p"
      [ -e "$run/$a.absent" ] && a=/dev/null; [ -e "$run/$b.absent" ] && b=/dev/null
      (cd "$run" && git diff --no-index --no-color --no-prefix "$a" "$b" | sed "s# orig/# a/#g; s# fixed/# b/#g") || true
    done < "$list" ;;
  *) echo "usage: swap.sh track|freeze|before|after|diff <run> <repo> [path]" >&2; exit 2 ;;
esac
