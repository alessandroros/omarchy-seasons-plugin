#!/bin/bash
# Seasonal wallpapers for the current Omarchy theme.
#   seasons.sh sync            show the photos of the season, and a new one each day
#   seasons.sh next            go to the next photo
#   seasons.sh season NAME     auto, winter, spring, summer or autumn; stays until changed
#   seasons.sh photo FILE      show one photo of the shown season
#   seasons.sh daily on|off    change photo every morning
#   seasons.sh state           everything the panel shows, as JSON
#
# Photos are copied next to the theme's own backgrounds in Omarchy's staged copy of it,
# ~/.local/state/omarchy/current. Only those copies are ever removed, and the theme
# itself is never changed.
set -euo pipefail
shopt -s nullglob

SEASONS=(winter spring summer autumn)
CURRENT="$HOME/.local/state/omarchy/current"
STAGED="$CURRENT/theme/backgrounds"
MINE="$HOME/.local/state/omarchy-seasons"
NEW_DAY_HOUR=6

THEME=$(cat "$CURRENT/theme.name" 2>/dev/null || true)
[[ $THEME == */* || $THEME == .* ]] && THEME=""

# A theme ships its own photos; ~/.config/omarchy/backgrounds adds them to any other
SOURCE=""
if [[ -n $THEME ]]; then
  for dir in "$HOME/.config/omarchy/backgrounds/$THEME/seasons" \
    "$HOME/.config/omarchy/themes/$THEME/seasons" "/usr/share/omarchy/themes/$THEME/seasons"; do
    if [[ -d $dir ]]; then SOURCE=$dir; break; fi
  done
fi
SAVED="$MINE/themes/$THEME"

known() { [[ " ${SEASONS[*]} " == *" $1 "* ]]; }
saved() { cat "$SAVED/$1" 2>/dev/null || true; }
save() { mkdir -p "$SAVED"; printf '%s\n' "$2" >"$SAVED/$1"; }

photos() {
  local f
  for f in "$SOURCE/$1"/*; do
    [[ -f $f && ! -L $f && ${f,,} =~ \.(jpe?g|png|webp|bmp)$ && $f != *$'\n'* ]] && printf '%s\n' "$f"
  done
  return 0
}

southern() {
  local zone
  zone=${SEASONS_ZONE:-$(readlink -f /etc/localtime)}
  zone=${zone#*/zoneinfo/}
  awk -v z="$zone" '$3 == z { found = substr($2, 1, 1) } END { exit found != "-" }' /usr/share/zoneinfo/zone.tab 2>/dev/null
}

calendar() {
  local month=$((10#${SEASONS_MONTH:-$(date +%m)})) name=""
  if southern; then month=$(((month + 5) % 12 + 1)); fi
  # A theme can move the borders: high up, winter lasts until March
  name=$(jq -r --argjson m "$month" '.months // {} | to_entries[] | select(.value | index($m)) | .key' \
    "$SOURCE/seasons.json" 2>/dev/null | head -n1) || true
  if ! known "$name"; then
    case $month in
      12 | 1 | 2) name=winter ;;
      3 | 4 | 5) name=spring ;;
      6 | 7 | 8) name=summer ;;
      *) name=autumn ;;
    esac
  fi
  echo "$name"
}

choice() {
  local c
  c=$(saved choice)
  if known "$c"; then echo "$c"; else echo auto; fi
}

season() {
  local c
  c=$(choice)
  if [[ $c == auto ]]; then calendar; else echo "$c"; fi
}

today() { echo "${SEASONS_DAY:-$(date -d "-$NEW_DAY_HOUR hours" +%F)}"; }
daily() { if [[ $(saved daily) == off ]]; then echo off; else echo on; fi; }
shown() { basename "$(readlink "$CURRENT/background" 2>/dev/null || true)"; }

# The bar icon follows this file: the shown season, or empty when there is none
announce() {
  [[ -f $MINE/active && $(cat "$MINE/active") == "$1" ]] || printf '%s\n' "$1" >"$MINE/active"
}

# Every copy put in the staged folder is recorded with its inode, size and time. A file
# that matches no record belongs to someone else, whatever its name or content, and is
# never changed, removed or recorded
mark() { stat -c "%i %s %.9Y ${1//%/%%}" -- "$STAGED/$1"; }
ours() { [[ -f $STAGED/$1 && ! -L $STAGED/$1 ]] && grep -qxF -- "$(mark "$1")" "$MINE/staged"; }

# Make sure photo $2 of season $1 is staged; fails when another file has its name
stage() {
  local name="season-$1-${2##*/}" tmp
  if ours "$name"; then
    [[ $2 -nt $STAGED/$name ]] || return 0
  elif [[ -e $STAGED/$name || -L $STAGED/$name ]]; then
    # Someone else's file: fine to show when it is the same photo, but not ours
    [[ ! -L $STAGED/$name ]] && cmp -s -- "$2" "$STAGED/$name"
    return
  fi
  tmp=$(mktemp "$STAGED/.season-XXXXXX") || return 1
  # A hard link never replaces a file that appeared in the meantime
  if cp --reflink=auto -- "$2" "$tmp" && chmod 644 "$tmp" &&
    { if ours "$name"; then mv -fT -- "$tmp" "$STAGED/$name"; else ln -T -- "$tmp" "$STAGED/$name"; fi; }; then
    mark "$name" >>"$MINE/staged"
    rm -f -- "$tmp"
  else
    rm -f -- "$tmp"
    return 1
  fi
}

# show [FILE | --next]
show() {
  local want=${1:-} s now new="" f name list=()
  if [[ -z $SOURCE ]]; then announce ""; return; fi
  s=$(season)
  mkdir -p "$STAGED"
  while IFS= read -r f; do
    if stage "$s" "$f"; then list+=("$f"); else echo "Kept another file named season-$s-${f##*/}" >&2; fi
  done < <(photos "$s")
  if ((${#list[@]} == 0)); then announce ""; echo "No photos for $s in $SOURCE" >&2; return 1; fi

  now=$(shown)
  if [[ -n $want && $want != --next ]]; then
    printf '%s\n' "${list[@]##*/}" | grep -qxF -- "$want" || return 1
    new="season-$s-$want"
  elif [[ $now != "season-$s-"* ]] || ! printf '%s\n' "${list[@]##*/}" | grep -qxF -- "${now#"season-$s-"}"; then
    # Back to the photo last seen in this season, or its first one
    new=$(saved "last-$s")
    printf '%s\n' "${list[@]##*/}" | grep -qxF -- "$new" || new=${list[0]##*/}
    new="season-$s-$new"
  elif [[ $want == --next ]]; then
    new=$(printf '%s\n' "${list[@]##*/}" | awk -v now="${now#"season-$s-"}" \
      'NR == 1 { first = $0 } take { print; done = 1; exit } $0 == now { take = 1 } END { if (!done) print first }')
    new="season-$s-$new"
  fi
  if [[ -n $new && $new != "$now" ]]; then omarchy-theme-bg-set "$STAGED/$new"; now=$new; fi
  save "last-$s" "${now#"season-$s-"}"
  announce "$s"
  clean "$s"
}

# Remove our own copies that are not of season $1, once the fade no longer needs them
clean() {
  local line name keep=() stale=()
  while IFS= read -r line; do
    name=${line#* * * }
    [[ -f $STAGED/$name && ! -L $STAGED/$name && $(mark "$name") == "$line" ]] || continue
    if [[ $name == "season-$1-"* && -f $SOURCE/$1/${name#"season-$1-"} ]]; then keep+=("$line"); else stale+=("$name"); fi
  done < <(sort -u "$MINE/staged")
  if ((${#stale[@]})); then
    sleep "${SEASONS_FADE:-2}"
    for name in "${stale[@]}"; do if ours "$name"; then rm -f -- "$STAGED/$name"; fi; done
  fi
  printf '%s\n' "${keep[@]}" >"$MINE/staged.new"
  mv "$MINE/staged.new" "$MINE/staged"
}

sync() {
  if [[ -n $SOURCE && $(saved day) != "$(today)" ]]; then
    local first
    first=$(saved day)
    save day "$(today)"
    if [[ -n $first && $(daily) == on ]]; then show --next; return; fi
  fi
  show
}

state() {
  if [[ -z $SOURCE ]]; then echo '{"season":""}'; return; fi
  local s conf='{}'
  s=$(season)
  conf=$(jq -c 'objects' "$SOURCE/seasons.json" 2>/dev/null) || true
  photos "$s" | jq -Rn --arg theme "$THEME" --arg season "$s" --arg choice "$(choice)" --arg daily "$(daily)" \
    --arg shown "$(shown)" --argjson conf "${conf:-{\}}" '
    {theme: $theme, season: $season, choice: $choice, daily: ($daily == "on"), shown: ($shown | ltrimstr("season-" + $season + "-")),
     photos: [inputs | {path: ., file: (split("/") | last)}
       | (.file | sub("\\.[^.]+$"; "") | sub("^[0-9]+[-_ ]+"; "") | gsub("[-_]+"; " ") | .[:80]) as $name
       # A title is text, or an object of texts by language code
       | .title = ($conf.titles[$season + "/" + .file]?
           | if type == "string" then .[:80]
             elif type == "object" then (with_entries(select(.value | type == "string") | .value |= .[:80]) | if . == {} then $name else . end)
             else $name end)]}'
}

mkdir -p "$MINE"
if [[ ${1:-} == state ]]; then
  [[ -f $MINE/active ]] || announce ""
  state
  exit
fi

# One change at a time: clicks and the daily change can overlap
exec 7>"$MINE/lock"
flock 7
touch "$MINE/staged"

case ${1:-} in
  sync) sync ;;
  next) show --next ;;
  season)
    [[ ${2:-} == auto ]] || known "${2:-}" || { echo "Unknown season: ${2:-}" >&2; exit 1; }
    [[ -n $SOURCE ]] || exit 1
    save choice "$2"
    show
    ;;
  photo)
    [[ -n $SOURCE && -n ${2:-} && $2 != */* ]] && photos "$(season)" | grep -qxF -- "$SOURCE/$(season)/$2" ||
      { echo "No such photo: ${2:-}" >&2; exit 1; }
    show "$2"
    ;;
  daily)
    [[ ${2:-} == on || ${2:-} == off ]] && [[ -n $SOURCE ]] || exit 1
    save daily "$2"
    ;;
  *) sed -n '2,12p' "$0"; exit 1 ;;
esac
