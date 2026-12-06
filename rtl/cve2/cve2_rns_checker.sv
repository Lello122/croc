/*Creo un modulo che faccia la somma in mod3 tra due operandi.
Mi conviene creare un modulo separato, dato che poi nel generatore di residui dovrò istanziarne
molti.*/
module mod3_adder (

  //Residui a 2 bit di a e b
  input logic [1:0] res_a_i,
  input logic [1:0] res_b_i,

  //Somma in mod3 tra i residui
  output logic [1:0] sum_mod3_o

);

  //Segnale interno per poter realizzare la somma in mod3 tra i residui a e b,
  //3 bit perchè potrei avere la somma tra a = 10 e b = 10, che fa 4(100 in binario),
  //e quindi ho bisogno di 3 bit per rappresentare il risultato
  logic [2:0] sum_mod3;

  //Concateniamo quindi i residui a e b con un bit a zero davanti prima di effettuare la somma.
  assign sum_mod3 = {1'b0, res_a_i} + {1'b0, res_b_i};

  //Ora dobbiamo fare la somma in mod3, quindi se il risultato della somma è maggiore di 2,
  //dobbiamo sottrarre 3 al risultato della somma, altrimenti il risultato della somma
  //è già corretto.
  assign sum_mod3_o = (sum_mod3 > 3'd2) ? (sum_mod3 - 3'd3) : (sum_mod3[1:0]);

endmodule


//GENERATORE DI RESIDUI!!!!
module residue_generator (

  //Dato in ingresso a 32bit
  input logic [31:0] data_i,

  //Residuo a 2 bit di data_i calcolato dal generatore di residui
  output logic [1:0] res_o

);

  //Il generatore di residui funziona tramite un albero di mod3 adders
  //Il primo step è quello di dividere il dato in ingresso in 16 blocchi da 2 bit
  //A tal proposito definisco il segnale
  logic [1:0] data_block [15:0];

  logic [1:0] sum_level_1 [7:0];
  logic [1:0] sum_level_2 [3:0];
  logic [1:0] sum_level_3 [1:0];
  logic [1:0] sum_level_4;

  genvar i;

  generate

    for (i = 0; i < 16; i++) begin
      assign data_block[i][1] = data_i[i*2+1] & ~data_i[i*2];
      assign data_block[i][0] = data_i[i*2] & ~data_i[i*2+1];
    end

  endgenerate

  //Ora dobbiamo fare la somma in mod3 tra i blocchi di dati, quindi dobbiamo istanziare
  //8 mod3 adders per il primo livello di somma.
  generate
    for (i = 0; i < 8; i++) begin
      mod3_adder i_mod3_adder(
        .res_a_i(data_block[i*2]),
        .res_b_i(data_block[i*2+1]),
        .sum_mod3_o(sum_level_1[i])
      );
    end
  endgenerate

  //Ora bisogna fare la somma in mod3 tra i risultati del primo livello di somma,
  //quindi dobbiamo istanziare
  //4 mod3 adders per il secondo livello di somma.
  generate
    for( i = 0; i< 4; i++) begin
      mod3_adder i_mod_3_adder(
        .res_a_i(sum_level_1[i*2]),
        .res_b_i(sum_level_1[i*2+1]),
        .sum_mod3_o(sum_level_2[i])
      );
    end
  endgenerate

  //Ora bisogna fare la somma in mod3 tra i risultati del secondo livello di somma,
  //quindi dobbiamo istanziare
  //2 mod3 adders per il terzo livello di somma.
  generate
    for( i = 0; i< 2; i++) begin
      mod3_adder i_mod_3_adder(
        .res_a_i(sum_level_2[i*2]),
        .res_b_i(sum_level_2[i*2+1]),
        .sum_mod3_o(sum_level_3[i])
      );
    end
  endgenerate

  //Ora bisogna fare la somma in mod3 tra i risultati del terzo livello di somma,
  //quindi dobbiamo istanziare
  //1 mod3 adder per il quarto livello di somma.
  mod3_adder i_mod_3_adder(
    .res_a_i(sum_level_3[0]),
    .res_b_i(sum_level_3[1]),
    .sum_mod3_o(sum_level_4)
  );

  //Infine assegniamo il risultato della somma in mod3 tra i residui a 2 bit di data_i al segnale di uscita res_o.
  assign res_o = sum_level_4;

endmodule

//Adesso importiamo il modulo dell'ALU per poter calcolare il residuo tra i due operandi A e B' (dove
// B' può essere B oppure !B), faremo poi la somma mod3 tra i due residui, calcoleremo inoltre
//il residuo della somma dell'ALU e faremo il confronto
module cve2_rns_checker (

  //Signals from ALU
  input logic [32:0] alu_a_i,
  input logic [32:0] alu_b_i,
  input logic [31:0] alu_res_i,
  input logic [33:0] alu_res_ext_i,

  output logic error_o
);

  //Definisco alcuni segnali interni per poter calcolare i residui e fare poi il confronto
  logic [1:0] alu_residue_a;
  logic [1:0] alu_residue_b;

  logic [1:0] residue_sum;

  logic [1:0] alu_sum_residue;

  logic c_in;
  logic [1:0] ext_c_in;

  logic c_out;
  logic [1:0] ext_c_out;

  logic [2:0] res_pred_temp;
  logic [1:0] res_pred;

  //Calcolo i residui dei due operandi ALU A e B'
  residue_generator i_residue_gen_a (
    .data_i(alu_a_i[32:1]),
    .res_o(alu_residue_a)
  );

  residue_generator i_residue_gen_b (
    .data_i(alu_b_i[32:1]),
    .res_o(alu_residue_b)
  );

  //Calcolo la somma in mod3 tra i due residui degli operandi ALU A e B'
  mod3_adder i_mod3_adder (
    .res_a_i(alu_residue_a),
    .res_b_i(alu_residue_b),
    .sum_mod3_o(residue_sum)
  );

  //Trovo il carry_in e il carry_out della somma dell'ALU,
  //che mi serviranno per calcolare il residuo della somma in mod3
  assign c_in = alu_a_i[0] & alu_b_i[0];
  assign c_out = alu_res_ext_i[33];

  assign ext_c_in = {1'b0, c_in};
  assign ext_c_out = {c_out, 1'b0};
  //Calcolo il residuo della somma in mod3 tra i due residui degli operandi ALU A e B'
  assign res_pred_temp = residue_sum + ext_c_in + ext_c_out;
  assign res_pred = (res_pred_temp > 3'd2) ? (res_pred_temp - 3'd3) : (res_pred_temp[1:0]);

  //Calcolo il residuo della somma dell'ALU
  residue_generator i_residue_gen_sum (
    .data_i(alu_res_i),
    .res_o(alu_sum_residue)
  );

  //Confronto il residuo della somma dell'ALU con la somma in mod3
  //dei residui degli operandi ALU A e B'
  assign error_o = (alu_sum_residue != res_pred);

endmodule

