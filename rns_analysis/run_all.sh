#!/usr/bin/env bash
# Rigenera tutte le netlist e tutti i report dell'analisi ALU + checker RNS.
# Va lanciato nel container con Yosys (con il plugin slang) e OpenSTA:
#   bash rns_analysis/run_all.sh
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

A=rns_analysis
TT=ihp13/pdk/lib/ez130_8t_tt_1p20v_25c.lib
FF=ihp13/pdk/lib/ez130_8t_ff_1p32v_m40c.lib

for tool in yosys sta; do
  command -v "$tool" >/dev/null || { echo "Manca '$tool': lancia lo script nel container."; exit 1; }
done

mkdir -p "$A/netlists" "$A/reports"

# Sintesi: l'ordine conta (merge usa le uscite di checker e alu_blackbox)
for step in checker alu_blackbox merge alu_original; do
  echo "[synth] $step"
  yosys -q -l "$A/reports/synth_$step.rpt" -s "$A/synth/$step.ys"
done

# STA: corner tt per la setup, corner ff per la hold
for case in checker alu alu_original full; do
  for corner in tt ff; do
    if [ "$corner" = tt ]; then lib=$TT; else lib=$FF; fi
    echo "[sta]   $case ($corner)"
    LIB=$lib sta -no_splash -exit "$A/sta/sta_$case.tcl" > "$A/reports/sta_${case}_${corner}.rpt"
  done
done

echo
echo "Ritardi (data arrival time) per report:"
grep -H "data arrival time" "$A"/reports/sta_*.rpt
