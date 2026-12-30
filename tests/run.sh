#!/bin/bash
# Runs seasons.sh in a throwaway home, with Omarchy's wallpaper command stubbed.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
export HOME; HOME=$(mktemp -d)
trap 'rm -rf "$HOME"' EXIT
C="$HOME/.local/state/omarchy/current"; T="$HOME/.config/omarchy/themes/demo"
mkdir -p "$HOME/bin" "$C/theme/backgrounds" "$T"/seasons/{winter,spring,summer,autumn}
printf '#!/bin/bash\nln -nsf "$1" "$HOME/.local/state/omarchy/current/background"\n' >"$HOME/bin/omarchy-theme-bg-set"
chmod +x "$HOME/bin/omarchy-theme-bg-set"
export PATH="$HOME/bin:$PATH" SEASONS_FADE=0 SEASONS_ZONE=/usr/share/zoneinfo/Europe/Rome SEASONS_MONTH=01 SEASONS_DAY=d1
for s in winter spring summer autumn; do for n in 1 2 3; do echo "$s$n" >"$T/seasons/$s/0$n-a_$s-peak.jpg"; done; done
echo x >"$T/seasons/winter/notes.txt"; ln -s /etc/hostname "$T/seasons/winter/09-link.jpg"
echo demo >"$C/theme.name"; echo own >"$C/theme/backgrounds/1-own.jpg"
fails=0
s() { bash "$here/seasons.sh" "$@"; }
bg() { basename "$(readlink "$C/background")"; }
is() { if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got '$2', want '$3'"; fails=$((fails + 1)); fi; }

s sync; is "winter in January" "$(bg)" season-winter-01-a_winter-peak.jpg
is "the theme's own backgrounds stay" "$(cat "$C/theme/backgrounds/1-own.jpg")" own
is "no text files or links" "$(ls "$C/theme/backgrounds" | grep -c '^season-')" 3
s sync; is "same day, same photo" "$(bg)" season-winter-01-a_winter-peak.jpg
export SEASONS_DAY=d2; s sync; is "new day, next photo" "$(bg)" season-winter-02-a_winter-peak.jpg
s photo 03-a_winter-peak.jpg; is "picked photo" "$(bg)" season-winter-03-a_winter-peak.jpg
s next; is "next wraps around" "$(bg)" season-winter-01-a_winter-peak.jpg
s season summer; is "picked season" "$(bg)" season-summer-01-a_summer-peak.jpg
is "icon follows" "$(cat "$HOME/.local/state/omarchy-seasons/active")" summer
SEASONS_MONTH=10 s sync; is "picked season stays" "$(bg)" season-summer-01-a_summer-peak.jpg
s next; s season auto; s season summer; is "season remembers its photo" "$(bg)" season-summer-02-a_summer-peak.jpg
s season auto; SEASONS_MONTH=04 s sync; is "spring in April" "$(cat "$HOME/.local/state/omarchy-seasons/active")" spring
SEASONS_ZONE=/usr/share/zoneinfo/Australia/Sydney s sync; is "January is summer in Sydney" "$(cat "$HOME/.local/state/omarchy-seasons/active")" summer
B="$C/theme/backgrounds"; s season winter; echo tool >"$B/other-tool.jpg"; echo mine >"$B/season-winter-99-user.jpg"; ln -s /etc/hostname "$B/season-autumn-01-a_autumn-peak.jpg"
rm "$B/season-winter-02-a_winter-peak.jpg"; echo replaced >"$B/season-winter-02-a_winter-peak.jpg"; echo taken >"$B/season-spring-01-a_spring-peak.jpg"
s season spring 2>/dev/null
is "our copies are removed" "$(ls "$B" | grep -c '^season-winter-0[13]')" 0
is "other tools' files stay" "$(cat "$B/other-tool.jpg" "$B/1-own.jpg" | xargs)" "tool own"
is "files named like ours stay" "$(cat "$B/season-winter-99-user.jpg" "$B/season-winter-02-a_winter-peak.jpg" | xargs)" "mine replaced"
is "a taken name is not overwritten" "$(cat "$B/season-spring-01-a_spring-peak.jpg")" taken
is "and not shown" "$(bg)" season-spring-02-a_spring-peak.jpg
s season autumn 2>/dev/null; is "links stay" "$(readlink "$B/season-autumn-01-a_autumn-peak.jpg")" /etc/hostname
rm -f "$B"/season-*; s season summer; cp "$T/seasons/winter/01-a_winter-peak.jpg" "$B/season-winter-01-a_winter-peak.jpg"; s season winter
s photo 01-a_winter-peak.jpg; is "an identical file can be shown" "$(bg)" season-winter-01-a_winter-peak.jpg
s next; is "next moves on from it" "$(bg)" season-winter-02-a_winter-peak.jpg
is "but is not recorded" "$(grep -c 'season-winter-01' "$HOME/.local/state/omarchy-seasons/staged")" 0
sed -i 's/$/ edited/' "$B/season-winter-03-a_winter-peak.jpg"
s season summer; is "and stays, with our edited copy" "$(ls "$B" | grep '^season-winter' | xargs)" "season-winter-01-a_winter-peak.jpg season-winter-03-a_winter-peak.jpg"
sleep 0.05; echo newer >"$T/seasons/summer/01-a_summer-peak.jpg"; s sync; is "our copy follows its source" "$(cat "$B/season-summer-01-a_summer-peak.jpg")" newer
is "no temporary files" "$(find "$B" -name '.season-*' | wc -l)" 0
rm -f "$B"/season-winter-* "$B"/season-spring-* "$B"/season-autumn-*; s season auto
echo '{"months":{"winter":[12,1,2,3]},"titles":{"winter/01-a_winter-peak.jpg":"<b>Peak</b>"}}' >"$T/seasons/seasons.json"
SEASONS_MONTH=03 s sync; is "theme moves the borders" "$(cat "$HOME/.local/state/omarchy-seasons/active")" winter
is "title from the theme" "$(s state | jq -r '.photos[0].title')" "<b>Peak</b>"
is "title from the file name" "$(s state | jq -r '.photos[1].title')" "a winter peak"
echo '{"titles":{"winter/01-a_winter-peak.jpg":{"en":"Peak","it":"Cima","xx":5},"winter/02-a_winter-peak.jpg":{},"winter/03-a_winter-peak.jpg":7}}' >"$T/seasons/seasons.json"
is "titles by language" "$(s state | jq -c '.photos[0].title')" '{"en":"Peak","it":"Cima"}'
is "empty or odd title" "$(s state | jq -c '[.photos[1,2].title]')" '["a winter peak","a winter peak"]'
echo 'not json' >"$T/seasons/seasons.json"; is "broken seasons.json" "$(s state | jq '.photos | length')" 3
s daily off; SEASONS_DAY=d9 s sync; a=$(bg); SEASONS_DAY=d10 s sync; is "daily change off" "$(bg)" "$a"
s photo ../../x 2>/dev/null; is "path refused" $? 1
s season nope 2>/dev/null; is "season refused" $? 1
is "theme untouched" "$(find "$T" -type f | wc -l)" 14
echo other >"$C/theme.name"; rm -rf "$C/theme/backgrounds"; mkdir "$C/theme/backgrounds"; echo o >"$C/theme/backgrounds/o.jpg"
s sync; is "other themes left alone" "$(ls "$C/theme/backgrounds")" o.jpg
is "icon hidden" "$(cat "$HOME/.local/state/omarchy-seasons/active")" ""
is "empty state" "$(s state)" '{"season":""}'
((fails == 0)) && echo "all passed" || { echo "$fails failed"; exit 1; }
