module cve2_rns_checker (alu_a_i, alu_b_i, alu_res_i, alu_res_ext_i, error_o);
  input  [32:0] alu_a_i;
  input  [32:0] alu_b_i;
  input  [31:0] alu_res_i;
  input  [33:0] alu_res_ext_i;
  output        error_o;
endmodule
