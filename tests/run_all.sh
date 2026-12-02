#!/bin/bash
# Lance les 352 combinaisons (+ 16 Classic) : 11 langues x DialogueUI x Spoken x variantes. Usage : bash tests/run_all.sh
cd "$(dirname "$0")"; D=".."; n=0; bad=0
for loc in enUS frFR deDE esES esMX itIT ptBR ruRU koKR zhCN zhTW; do for dui in 0 1; do for sp in 0 1; do
for g in 0 1; do for ng in 0 1; do for nb in 0 1; do
out=$(GLOBALS=$g NOGRADIENT=$ng NOBUBBLEART=$nb texlua run.lua $loc $dui $sp $D 2>&1 | tail -1); n=$((n+1))
echo "$out" | grep -q " 0 failed, 0 runtime" || { bad=$((bad+1)); echo "$loc dui=$dui spoken=$sp G=$g NG=$ng NB=$nb: $out"; }
done; done; done; done; done; done
# Versions Classic simulees (fonctions modernes absentes) : enUS et frFR, avec et sans DialogueUI / Spoken.
for fl in era tbc; do for loc in enUS frFR; do for dui in 0 1; do for sp in 0 1; do
out=$(FLAVOR=$fl texlua run.lua $loc $dui $sp $D 2>&1 | tail -1); n=$((n+1))
echo "$out" | grep -q " 0 failed, 0 runtime" || { bad=$((bad+1)); echo "FLAVOR=$fl $loc dui=$dui spoken=$sp: $out"; }
done; done; done; done; echo "runs=$n failed=$bad"
# Limites de Lua 5.1 (le jeu) plus strictes que texlua : pile du chunk < 250, 200 variables locales.
cd "$D"; for f in *.lua; do texluac -l -p "$f" | awk -v f="$f" '/slots/ { for (i = 1; i <= NF; i++) if ($i == "slots,") if ($(i-1) + 0 >= 240) { print "Lua 5.1 stack too close to its limit in " f ": " $0; bad = 1 } } END { exit bad }' || echo "runs=check failed=1"; done
# Les .toc des autres versions du jeu : identiques a Storytale.toc, sauf la ligne Interface.
for t in Storytale_Vanilla.toc Storytale_TBC.toc; do
  [ -f "$t" ] && { diff <(grep -v '^## Interface' Storytale.toc) <(grep -v '^## Interface' "$t") >/dev/null || echo "runs=toc failed=1 ($t differs from Storytale.toc)"; }
done
