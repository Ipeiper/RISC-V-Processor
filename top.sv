`include "controller.sv"
`include "memory.sv"
`include "ALU.sv"
`include "immext.sv"
`include "register.sv"
`include "pc_unit.sv"
//Main code document where everything comes together



module top (
    input logic clk,
    output logic LED, 
    output logic RGB_R, 
    output logic RGB_G, 
    output logic RGB_B
);
    pc_unit u0 (
        .clk            (clk), 
        .reset          (reset), 
        .wren           (wren), 
        .pc_sel         (pc_sel), 
        .alu_target     (alu_target),
        .pc             (pc),
        .pc_plus_4      (pc_plus_4)
    );
    register u1 (
        .clk            (clk), 
        .reset          (reset),
        .r_wren         (r_wren),
        .rdsrc          (rdsrc),
        .instruction    (instruction),
        .pc_plus_4      (pc_plus_4)
        .dout           (dout),
        .alu_result     (alu_result),
        .imm_etx        (imm_etx),
        .rs1v           (rs1v),
        .rs2v           (rs2v)
    )
    immext u2 (
        .inst           (instruction),
        .imm_src        (imm_src),
        .imm_ext        (imm_ext)
    )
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
        .output         (output),
        .Zero           (Zero),
        .Negative       (Negative),
        .Carry          (Carry),
        .Overflow       (Overflow),
        .Exception      (Exception)
    )
    controller u4 (
        .clk            (clk), 
        .reset          (reset),
        .instruction    (instruction),
        .ALUZero        (Zero),
        .ALUNeg         (Negative),
        .ALUCarry       (Carry),
        .ALUOver        (Overflow),
        
    )
    memory #(
        .IMEM_INIT_FILE_PREFIX  ("rv32i_test")
    ) u_ (
        .clk            (clk), 
        .funct3         (funct3), 
        .dmem_wren      (dmem_wren), 
        .dmem_address   (dmem_address), 
        .dmem_data_in   (dmem_data_in), 
        .imem_address   (imem_address), 
        .imem_data_out  (imem_data_out), 
        .dmem_data_out  (dmem_data_out), 
        .reset          (reset), 
        .led            (led), 
        .red            (red), 
        .green          (green), 
        .blue           (blue)
    );


endmodule
