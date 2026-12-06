# STA - ALU + checker (netlist gerarchica del passo 3)
# Libreria: variabile d'ambiente LIB (run_all.sh usa il corner tt per la setup
# e il corner ff per la hold); senza LIB usa il corner tipico.
# Da lanciare dalla radice del repository (vedi rns_analysis/run_all.sh).
if {[info exists ::env(LIB)]} {
  set lib $::env(LIB)
} else {
  set lib ihp13/pdk/lib/ez130_8t_tt_1p20v_25c.lib
}
read_liberty $lib
read_verilog rns_analysis/netlists/alu_rns_ez130.v
link_design cve2_alu
read_sdc rns_analysis/sta/comb.sdc
report_units
report_checks -path_delay max -format full_clock_expanded
report_checks -path_delay min -format full_clock_expanded
report_checks -path_delay max -to [get_ports rns_error_o] -format full_clock_expanded
report_checks -path_delay min -to [get_ports rns_error_o] -format full_clock_expanded
