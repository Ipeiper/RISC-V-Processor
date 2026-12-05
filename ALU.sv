//This is the main ALU where the big the arithmetic operations happen
//Ian


/*
0000	ADD
0001	SUB
0010	AND
0011	OR
0100	XOR
0101	SLL
0110	SRL
0111	SRA
1000	SLT
1001	SLTU
1010    ADD & Clear Last Bit (&~1)  (Make the clear last bit happen after the main alu, so interpret this code as add and then a seperate if statement after the case)
*/
/*
generate the following outputs
Zero
Negative
Carry (1=no borrow)
Overflow
*/

module ALU (
    input logic clk,
    //reset logic
    input logic [0:0] reset,
    //the 0 input to the A multiplexer: RS 1
    input logic [31:0] ALUA0,
    //the 1 input to the A multiplexer: Old PC
    input logic [31:0] ALUA1,
    //controls which input to the A multiplexer is used
    input logic [0:0]  ALUsrcA,
    // the 0 input to the B multiplexer: RS 2
    input logic [31:0] ALUB0,
    //the 1 input to the B multiplexer: Immmediate extender
    input logic [31:0] ALUB1,
    //controls which input to the B multiplexer is used
    input logic [0:0]  ALUsrcB,
    //the control signal for the ALU
    input logic [3:0]  ALUctrl,
    //controls the enable signal for the alu output multiplexer
    input logic [0:0]  ALUreg,
    //the selector that decides whether to use the value directly from the ALU or from the ALU OUTput register
    input logic [0:0]  ALUoutsrc,
    //the actual output of the ALU multiplexer
    output logic [31:0] alu_result,
    //Zero Flag, gets asserted when the output is zero
    output logic [0:0] Zero,
    //Negative Flag, gets asserted when the output is negative
    output logic [0:0] Negative,
    //Carry Flag, gets asserted when we overflow during an unsigned addition
    output logic [0:0] Carry,
    //Overflow Flag, gets asserted when we overflow during a signed addition
    output logic [0:0] Overflow,
    //defines exception as an output so It can be refrenced in top
    output logic [0:0] Exception
);

//The outputs of ALUA and B, assigned in their respective Multiplexers
logic [31:0] ALUAout;
logic [31:0] ALUBout;

//the output of the alu unit, to be sent to the ALU output multiplexer and register
logic [31:0] ALUout;
// temporary output from the ALU, used internally
logic [31:0] ALUtempout;
//the output from the ALU register
logic [31:0] ALUregout;

//defines exception for when we get an illegal control code, throws it high
logic [0:0] exception;
assign Exception = exception;

//Main ALU Unit
always_comb begin
    //Default sets so that it doesnt infer stuff its not suposed to
    ALUtempout = 32'd0;
    Overflow = 1'b0;
    Carry = 1'b0;
    exception = 1'b0;
    unique case (ALUctrl)
    4'b0000, 4'b1010: begin // Add
        ALUtempout = ALUAout + ALUBout;
        // sets overflow high when overflow happens during signed operations
        Overflow = (ALUAout[31] != ALUBout[31]) && (ALUtempout[31] != ALUAout[31]);
        // tells whether a barrow happened in an unsigned addition.
        Carry = (ALUAout >= ALUBout);
    end
    4'b0001: begin // Subtract
        ALUtempout = ALUAout - ALUBout;
        // sets overflow high when overflow happens during signed operations
        Overflow = (ALUAout[31] != ALUBout[31]) && (ALUtempout[31] != ALUAout[31]);
        // tells whether a barrow happened in an unsigned subtraction.
        Carry = (ALUAout >= ALUBout);
    end
    4'b0010: // And
        ALUtempout = ALUAout & ALUBout;
    4'b0011: // Or
        ALUtempout = ALUAout | ALUBout;
    4'b0100: // XOR
        ALUtempout = ALUAout ^ ALUBout;
    4'b0101: // SLL
        ALUtempout = ALUAout << ALUBout[4:0];
    4'b0110: // SRL
        ALUtempout = ALUAout >> ALUBout[4:0];
    4'b0111: // SRA
        ALUtempout = $signed(ALUAout) >>> ALUBout[4:0];
    4'b1000: // SLT
        ALUtempout = ($signed(ALUAout) < $signed(ALUBout)) ? 32'd1 : 32'd0;
    4'b1001: // SLTU
        ALUtempout = (ALUAout < ALUBout) ? 32'd1 : 32'd0;
    default: begin // means there is an error and therefore throws exception high
        ALUtempout = 32'b0;
        exception = 1'b1;
    end
    endcase
end
//Assign The Flags
assign Zero     = (ALUout == 32'd0);
assign Negative = ALUout[31];

//runs the clearing of the last bit
always_comb begin
    if (ALUctrl == 4'b1010) begin
        ALUout = {ALUtempout[31:1],1'b0};
    end
    else begin
        ALUout = ALUtempout;
    end
end

//ALUA multiplexer
always_comb begin
    ALUAout = 32'd0;
    unique case (ALUsrcA)
        1'b0:
        ALUAout = ALUA0;
        1'b1:
        ALUAout = ALUA1;
    endcase
end

//ALUB multiplexer
always_comb begin
    ALUBout = 32'd0;
    unique case (ALUsrcB)
        1'b0:
        ALUBout = ALUB0;
        1'b1:
        ALUBout = ALUB1;
    endcase
end

//ALU output register
always_ff @(posedge clk) begin
    if (reset) begin
        ALUregout <= 32'b0;
    end
    else if (ALUreg) begin
        ALUregout <= ALUout;
    end

end

//ALU output multiplexer
always_comb begin
    alu_result = 32'd0;
    unique case (ALUoutsrc)
        1'b0:
        alu_result = ALUregout;
        1'b1:
        alu_result = ALUout;
    endcase
end

endmodule