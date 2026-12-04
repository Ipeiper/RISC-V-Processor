`include "controller.sv"
`include "memory.sv"
`include "ALU.sv"
`include "immext.sv"
`include "register.sv"
`include "pc_unit.sv"
`include "IR.sv"
//Main code document where everything comes together



module top (
    input logic clk,
    output logic LED, 
    output logic RGB_R, 
    output logic RGB_G, 
    output logic RGB_B
);
    logic reset = 1'b1;

    always_ff @(posedge clk) begin
        reset <= 1'b0;
    end
    pc_unit u0 (
        .clk            (clk), 
        .reset          (reset), 
        .PCwren         (PCwren), 
        .pc_sel         (pc_sel), 
        .alu_target     (alu_result),
        .pc             (pc),
        .pc_plus_4      (pc_plus_4)
    );
    register u1 (
        .clk            (clk), 
        .reset          (reset),
        .r_wren         (r_wren),
        .rdsrc          (rdsrc),
        .instruction    (instruction),
        .pc_plus_4      (pc_plus_4),
        .dout           (dout),
        .alu_result     (alu_result),
        .imm_ext        (imm_ext),
        .rs1v           (rs1v),
        .rs2v           (rs2v)
    );
    immext u2 (
        .inst           (instruction),
        .imm_src        (imm_src),
        .imm_ext        (imm_ext)
    );
    ALU u3 (
        .clk            (clk), 
        .reset          (reset),
        .ALUA0          (rs1v),
        .ALUA1          (pc),
        .ALUsrcA        (ALUSrcA),
        .ALUB0          (rs2v),
        .ALUB1          (imm_ext),
        .ALUSrcB        (ALUSrcB),
        .ALUctrl        (ALUctrl),
        .ALUreg         (ALUreg),
        .ALUoutsrc      (ALUoutsrc),
        .output         (alu_result),
        .Zero           (Zero),
        .Negative       (Negative),
        .Carry          (Carry),
        .Overflow       (Overflow),
        .Exception      (Exception)
    );
    controller u4 (
        .clk            (clk), 
        .reset          (reset),
        .instruction    (instruction),
        .ALUZero        (Zero),
        .ALUNeg         (Negative),
        .ALUCarry       (Carry),
        .ALUOver        (Overflow),
        .ALUout         (ALUreg),
        .ALUctrl        (ALUctrl),
        .ALUsel         (ALUoutsrc),
        .regwren        (regwren),
        .DMEMwren       (DMEMwren),
        .immextctrl     (imm_src),
        .PCsrc          (pc_sel),
        .PCwren         (PCwren),
        .IRctrl         (IRctrl),
        .ALUSrcA        (ALUSrcA),
        .ALUSrcB        (ALUSrcB),
        .rdsrc          (rdsrc),
        .funct3         (funct3)
    );
    IR u5 (
        .clk            (clk), 
        .reset          (reset), 
        .IRctrl         (IRctrl),
        .inst_next      (fetched_instruction),
        .instruction    (instruction)
    );
    memory #(
        .IMEM_INIT_FILE_PREFIX  ("rv32i_test")
    ) u6 (
        .clk            (clk), 
        .funct3         (funct3), 
        .dmem_wren      (DMEMwren), 
        .dmem_address   (output), 
        .dmem_data_in   (rs2v), 
        .imem_address   (pc), 
        .imem_data_out  (fetched_instruction), 
        .dmem_data_out  (dout), 
        .reset          (), 
        .led            (led), 
        .red            (red), 
        .green          (green), 
        .blue           (blue)
    );


endmodule
