// Copyright 2024 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Authors:
// - Philippe Sauter <phsauter@iis.ee.ethz.ch>
// - Enrico Zelioli <ezelioli@iis.ee.ethz.ch>

`define TRACE_WAVE

//Definisco il path dell'ALU per poter recuperare i segnali degli operandi e
//fare l'injection dell'errore
`define RNS_ALU_PATH i_croc_soc.i_croc.i_core_wrap.i_core.ex_block_i.alu_i

module tb_croc_soc #(
  parameter int unsigned GpioCount = 32
);

  import tb_croc_pkg::*;

  // Signals fully controlled by the VIP
  // use VIP functions/tasks to manipulate these signals
  logic rst_n;
  logic sys_clk;
  logic ref_clk;

  logic jtag_tck;
  logic jtag_trst_n;
  logic jtag_tms;
  logic jtag_tdi;
  logic jtag_tdo;

  logic uart_rx;
  logic uart_tx;

  // Signals partially controlled by the VIP
  logic [GpioCount-1:0] gpio_in;
  logic [GpioCount-1:0] gpio_out;
  logic [GpioCount-1:0] gpio_out_en;

  // Signals controlled by the testbench

  /////////////////////////////
  //  Command Line Arguments //
  /////////////////////////////

  string binary_path;

  initial begin
    // $value$plusargs defines what to look for (here +binary=...)
    if ($value$plusargs("binary=%s", binary_path)) begin
      $display("Running program: %s", binary_path);
    end else begin
      $display("No binary path provided. Running helloworld.");
      binary_path = "../sw/bin/helloworld.hex";
    end
  end

  ////////////
  //  VIP   //
  ////////////
  // Verification IP
  // - drives clocks and resets
  // - provides helper tasks and functions for JTAG, namely:
  //   - jtag_load_hex: loads a hex file into the DUT's memory
  //   - jtag_write_reg32: write 32-bit value to DUT
  //   - jtag_read_reg32: read 32-bit value from DUT
  //   - jtag_halt / jtag_resume: control core execution
  //   - jtag_wait_for_eoc: wait for end of code execution (core writes non-zero to status register)
  // - prints UART output to console (you can also write via uart_write_byte)
  // - internal GPIO loopback for helloworld test

  croc_vip #(
    .GpioCount ( GpioCount )
  ) i_vip (
    .rst_no        ( rst_n       ),
    .sys_clk_o     ( sys_clk     ),
    .ref_clk_o     ( ref_clk     ),
    .jtag_tck_o    ( jtag_tck    ),
    .jtag_trst_no  ( jtag_trst_n ),
    .jtag_tms_o    ( jtag_tms    ),
    .jtag_tdi_o    ( jtag_tdi    ),
    .jtag_tdo_i    ( jtag_tdo    ),
    .uart_rx_o     ( uart_rx     ),
    .uart_tx_i     ( uart_tx     ),
    .gpio_out_en_i ( gpio_out_en ),
    .gpio_out_i    ( gpio_out    ),
    .gpio_in_o     ( gpio_in     )
  );

  ////////////
  //  DUT   //
  ////////////

  `ifdef TARGET_NETLIST_YOSYS
  \croc_soc$croc_chip.i_croc_soc i_croc_soc (
  `else
  croc_soc #(
    .GpioCount ( GpioCount )
  ) i_croc_soc (
  `endif
    .clk_i         ( sys_clk     ),
    .rst_ni        ( rst_n       ),
    .ref_clk_i     ( ref_clk     ),
    .testmode_i    ( 1'b0        ),
    .status_o      (             ),
    .jtag_tck_i    ( jtag_tck    ),
    .jtag_tdi_i    ( jtag_tdi    ),
    .jtag_tdo_o    ( jtag_tdo    ),
    .jtag_tms_i    ( jtag_tms    ),
    .jtag_trst_ni  ( jtag_trst_n ),
    .uart_rx_i     ( uart_rx     ),
    .uart_tx_o     ( uart_tx     ),
    .gpio_i        ( gpio_in     ),
    .gpio_o        ( gpio_out    ),
    .gpio_out_en_o ( gpio_out_en )
  );

  /////////////////
  //  Testbench  //
  /////////////////

  logic [31:0] tb_data;

  // ---------------------------------------------------------------------------
  // RNS fault injection
  // ---------------------------------------------------------------------------

  //Leggiamo gli operandi ALU A e B'
  wire [31:0] alu_operand_a = `RNS_ALU_PATH.operand_a_i;
  wire [31:0] alu_operand_b = `RNS_ALU_PATH.operand_b_i;

  //Definisco le operazioni da alterare, mettendo in AND i due valori degli operandi,
  //in modo tale da poter ottenere un segnale che mi dice quando fare l'injection dell'errore.
  //Le operazioni da alterare sono:
  // ADD: 100 + 42
  // ADD: 120 + 99
  // SUB: 120 - 99
  // SUB: 35 - 8
  //Sono contenute nel file test_compute.c

  // ADD: 120 + 99
  wire target_add_100_42 =
      //(`RNS_ALU_PATH.operator_i == cve2_pkg::ALU_ADD) &&
      (alu_operand_a == 32'd100) &&
      (alu_operand_b == 32'd42);

  // ADD: 120 + 99
  wire target_add_120_99 =
      //(`RNS_ALU_PATH.operator_i == cve2_pkg::ALU_ADD) &&
      (alu_operand_a == 32'd120) &&
      (alu_operand_b == 32'd99);

  // 120 - 21 = 99
  wire target_sub_120_99 =
      //(`RNS_ALU_PATH.operator_i == cve2_pkg::ALU_ADD) &&
      (alu_operand_a == 32'd120) &&
      (alu_operand_b == 32'd99);

  // 35 - 27 = 8
  wire target_sub_35_8 =
      //(`RNS_ALU_PATH.operator_i == cve2_pkg::ALU_ADD) &&
      (alu_operand_a == 32'd35) &&
      (alu_operand_b == 32'd8);

  wire target_operation =
      target_add_100_42 ||
      target_add_120_99 ||
      target_sub_120_99 ||
      target_sub_35_8;

        always_comb begin
    if (target_operation) begin
      force `RNS_ALU_PATH.adder_result =
          `RNS_ALU_PATH.adder_result ^ 32'h00000001;
    end else begin
      release `RNS_ALU_PATH.adder_result;
    end
  end

 /*

  //Variabile che indica lo stato del fault injection, se è attivo o meno, inizialmente è disattivo.
  logic fault_active = 1'b0;

  always @(negedge sys_clk) begin

      if (!rst_n) begin
          if (fault_active) begin
              release `RNS_ALU_PATH.adder_result;
          end

          fault_active = 1'b0;
      end

      else begin

          // Iniezione del fault quando viene riconosciuta
          // una delle operazioni target
          if (target_operation && !fault_active) begin

              // Invertiamo il bit meno significativo
              // del risultato calcolato dall'adder
              force `RNS_ALU_PATH.adder_result =
                  `RNS_ALU_PATH.adder_result ^ 32'h00000001;

              fault_active = 1'b1;
          end

          // Rimuoviamo il fault quando l'operazione termina
          else if (!target_operation && fault_active) begin

              release `RNS_ALU_PATH.adder_result;

              fault_active = 1'b0;
          end

      end
  end */

  initial begin
    $timeformat(-9, 0, "ns", 12); // 1: scale (ns=-9), 2: decimals, 3: suffix, 4: print-field width

    // wait for reset
    #ClkPeriodSys;

    #1us;
    if ($isunknown(jtag_tdo)) begin
      $fatal(1, "[JTAG] Output is unknown (X) after reset");
    end

    // init jtag
    i_vip.jtag_init();

    // write test value to sram
    i_vip.jtag_write_reg32(SramBaseAddr, 32'h1234_5678, 1'b1);

    // load binary to sram
    i_vip.jtag_load_hex(binary_path);

    // wake core from WFI by writing to CLINT msip
    $display("@%t | [CORE] Waking core via CLINT msip", $time);
    i_vip.jtag_write_reg32(ClintBaseAddr, 32'h1);

    // halt core
    //i_vip.jtag_halt();

    // resume core
    //i_vip.jtag_resume();

    // wait for non-zero return value (written into core status register)
    $display("@%t | [CORE] Wait for end of code...", $time);
    i_vip.jtag_wait_for_eoc(tb_data);

    // finish simulation
    repeat(50) @(posedge sys_clk);
    $finish();
  end

  ////////////////
  //  Waveform  //
  ////////////////
  // start waveform dump at time 0, independent of stimuli
  initial begin
    `ifdef TRACE_WAVE
      $dumpfile("croc.vcd");
      $dumpvars(1, i_croc_soc);
    `endif
  end

  // flush waveform dump when simulation ends
  final begin
    `ifdef TRACE_WAVE
      $dumpflush;
    `endif
  end

endmodule
