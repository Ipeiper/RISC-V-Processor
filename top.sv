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
    logic PCwren;
    logic pc_sel;
    logic [31:0] alu_result;
    // logic [31:0] alu_result = 31'd0;
    logic [31:0] pc;
    // logic [31:0] pc = 31'h1000;
    logic [31:0] pc_plus_4;
    logic regwren;
    logic [1:0] rdsrc;
    logic [31:0] instruction;
    logic [31:0] dout;
    logic [31:0] imm_ext;
    logic [31:0] rs1v;
    logic [31:0] rs2v;
    // logic [31:0] rs2v = 31'd0;
    logic [2:0] imm_src;
    logic ALUsrcA;
    logic ALUsrcB;
    logic [3:0] ALUctrl;
    logic ALUreg;
    logic ALUoutsrc;
    logic Zero;
    logic Negative;
    logic Carry;
    logic Overflow;
    logic ALUException;
    logic IRctrl;
    logic DMEMwren;
    // logic DMEMwren = 1'b0;
    logic [2:0] funct3;
    // logic [2:0] funct3 = 3'b010;
    logic ConException;
    logic [31:0] fetched_instruction;
    logic led;
    logic red;
    logic blue;
    logic green;

    // Once the first clock cycle is complete, reset is set to 0
    always_ff @(posedge clk) begin
        reset <= 1'b0;
    end
    pc_unit u0 (
        .clk            (clk), 
        .reset          (reset), 
        .PCwren         (PCwren), 
        .pc_sel         (pc_sel), 
        .alu_result     (alu_result),
        .pc             (pc),
        .pc_plus_4      (pc_plus_4)
    );
    register u1 (
        .clk            (clk), 
        .reset          (reset),
        .regwren        (regwren),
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
        .ALUsrcA        (ALUsrcA),
        .ALUB0          (rs2v),
        .ALUB1          (imm_ext),
        .ALUsrcB        (ALUsrcB),
        .ALUctrl        (ALUctrl),
        .ALUreg         (ALUreg),
        .ALUoutsrc      (ALUoutsrc),
        .alu_result     (alu_result),
        .Zero           (Zero),
        .Negative       (Negative),
        .Carry          (Carry),
        .Overflow       (Overflow),
        .Exception      (ALUException)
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
        .ALUsrcA        (ALUsrcA),
        .ALUsrcB        (ALUsrcB),
        .rdsrc          (rdsrc),
        .funct3         (funct3),
        .Exception      (ConException)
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
        .dmem_address   (alu_result), 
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

    assign LED = ~led;
    assign RGB_R = ~red;
    assign RGB_G = ~green;
    assign RGB_B = ~blue;

endmodule
