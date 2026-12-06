# Analisi ALU CVE2 + checker RNS mod 3

Questa cartella contiene la sintesi e l'analisi temporale statica (STA) della
`cve2_alu` con il checker RNS mod 3 (`rtl/cve2/cve2_rns_checker.sv`), sulla
libreria EZ130 8T. L'RTL del checker e la sua integrazione nel core stanno in
`rtl/cve2/`; qui ci sono solo gli script, i vincoli, le netlist e i report.

## Come rigenerare tutto

Dalla radice del repository, nel container con Yosys (plugin slang) e OpenSTA:

```bash
bash rns_analysis/run_all.sh
```

Lo script sintetizza i quattro casi, lancia la STA su ciascuno ai corner tt e ff
e alla fine stampa i ritardi. Le netlist finiscono in `netlists/`, i log e i
report in `reports/` (estensione `.rpt`, perche' i `.log` sono esclusi dal
`.gitignore` di croc).

## Struttura

| Percorso | Contenuto |
| --- | --- |
| `synth/checker.ys` | Passo 1: checker da solo -> `netlists/checker_ez130.v` |
| `synth/alu_blackbox.ys` | Passo 2: ALU con il checker come black box -> `netlists/alu_bb_ez130.v` |
| `synth/merge.ys` | Passo 3: unione dei passi 1 e 2 -> `netlists/alu_rns_ez130.v` |
| `synth/alu_original.ys` | Riferimento: ALU originale senza checker -> `netlists/alu_original_ez130.v` |
| `sta/sta_checker.tcl` | STA del checker da solo |
| `sta/sta_alu.tcl` | STA dell'ALU del passo 2, con il checker sostituito da `checker_stub.v` |
| `sta/sta_alu_original.tcl` | STA dell'ALU originale |
| `sta/sta_full.tcl` | STA di ALU + checker, con i percorsi max e min verso `rns_error_o` |
| `sta/comb.sdc` | Vincoli comuni: clock virtuale 10 ns, ritardi esterni nulli |
| `sta/checker_stub.v` | Modulo vuoto con le sole porte del checker |
| `figures/` | Schema RTL del checker (`yosys show`) |

## Perche' la sintesi e' divisa in tre passi

Il checker e' corretto: in assenza di guasti `error_o` vale sempre 0. Se checker
e sommatore finiscono nella stessa rete (`read_slang` appiattisce la gerarchia
per default), ABC lo dimostra con il SAT sweeping (`&fraig`, `&dch`) e collega
`rns_error_o` alla costante 0. Sintetizzando l'ALU con il checker come black box,
ABC non vede dentro il checker e non puo' fare questa semplificazione.

L'ALU originale di riferimento e' `rtl/cve2/cve2_alu_original.sv`, identica alla
`cve2_alu.sv` di upstream. Definisce anch'essa `module cve2_alu` e non e' nel
`Bender.yml`: non va letta insieme a `rtl/cve2/cve2_alu.sv`.

Nel flusso completo di croc (`yosys/scripts/yosys_synthesis.tcl`) il checker non
e' ancora protetto: per mantenerlo servono `keep_hierarchy` sul checker e un
carico (o `dont_touch`) sul registro `rns_checker_error_q` in `cve2_core.sv`.

## Limiti

- Moduli combinatori, analizzati con un clock virtuale: la hold con ritardi esterni
  nulli e' rispettata per costruzione, il valore utile e' il ritardo minimo.
- Analisi pre-layout: clock ideale, nessuna parassitica dei fili.
- Corner disponibili: tt (1,20 V, 25 C) e ff (1,32 V, -40 C); manca il corner lento.
