//This is the controller
// it should be controlled by a FSM that defines the phases of the multi cycle processor
// needs to know when to go back to start and cycle
// should go to the next phase each 
//Ian

module controller (
    input logic clk,
    //reset signal
    input logic [0:0]reset,
    //Instruction is the 32 bit long instruction coming from the instruction register
    //It will get pared down into its sub parts based on a number of factors
    input logic [31:0] instruction,
    //The Zero flag from the ALU, used for operations like branch and comparison
    input logic [0:0] ALUZero,
    // the Negative flag from the ALU, tells us if the output is negative
    input logic [0:0] ALUNeg,
    // the Carry flag from the ALU, tells us if the alu overflowed when it did an unsigned operation
    input logic [0:0] ALUCarry,
    // the Overflow flag from the ALU, tells us if the alu overflowed when it did a signed operation
    input logic [0:0] ALUOver,

    //Outputs
    //1' controls whether to write current ALU output signal to micro arch register ALUout
    output logic [0:0] ALUout,
    //4' Controls what type of opperation the ALU does
    output logic [3:0] ALUctrl,
    //1' controls whether we use alu value held in ALUout or the new alu value
    output logic [0:0] ALUsel,
    //1' write enable for the register file
    output logic [0:0] regwren,
    //1' write enable for the dmem file
    output logic [0:0] DMEMwren,
    //control signal for the immediate control
    //000 is I type, 001 is S type, 010 is J type, 011 is B type ,100 is U type
    output logic [2:0] immextctrl,
    //selector for where to source the input of PC from
    output logic [0:0] PCsrc,
    //Write enable for the pc counter
    output logic [0:0] PCwren,
    //controls when the instruction register should accept and hold the new input
    output logic [0:0] IRctrl,
    //selector for the multiplexer that controls the source for the ALU A channel
    output logic [0:0] ALUsrcA,
    //selector for the multiplexer that controls the source for the ALU B channel
    output logic [0:0] ALUsrcB,
    //controls the write register destination multiplexer 
    output logic [1:0] rdsrc,
    //outputs field func 3 from the instruction for use in the DMEM
    output logic [2:0] funct3,

    //Exception signal
    output logic [0:0] Exception
);

//pulls the opcode out of the instruciton
logic [6:0] opcode;
logic [6:0] funct7;

assign opcode = instruction[6:0];
assign funct3 = instruction[14:12];
assign funct7 = instruction[31:25];
//The numerical versions of the type words
localparam RTYPE = 3'b000;
localparam JTYPE = 3'b001;
localparam STYPE = 3'b010;
localparam ITYPE = 3'b011;
localparam BTYPE = 3'b100;
localparam UTYPE = 3'b101;
//variable defining instruction type
logic [2:0] inst_type;
//new type to define the current instruction
typedef enum logic [5:0] {
    LUI, AUIPC, JAL, JALR,
    BEQ, BNE, BLT, BGE, BLTU, BGEU,
    LB, LH, LW, LBU, LHU,
    SB, SH, SW,
    ADDI, SLTI, SLTIU, XORI, ORI, ANDI,
    SLLI, SRLI, SRAI,
    ADD, SUB, SLL, SLT, SLTU, XOR, SRL, SRA, OR, AND,
    ILLEGAL
} instruction_t;
//defines the current instruction using the new type
instruction_t curinst;

//defines exception for when we try and decode an invalid instruction, throws it high
logic [0:0] exception = 1'b0;
assign Exception = exception;

//Phase is the main variable behind the state of the FSM
logic [2:0]phase = 3'b0;


//Main FSM that controls the processor
//seperated into different phases that are the cycles used by the processor
always_ff @(posedge clk or posedge reset) begin
    if (reset) begin
        phase <= 3'b0;
        {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000000000;
        exception <= 0;
    end
    else begin
    unique case (phase)
        0:  // the very first phase. this is where we fetch the instruction. therefore, we have no clue what the instruction is and cannot use it
            begin
            //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
              {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000000000;
            phase <= 5;
        end
        5:  // fetch wait phase: imem has now sampled the new PC, so its output will be valid next cycle
            begin
            //sets IRctrl=1, everything else 0
            //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=1,rdsrc=00
            {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000000100;
            phase <= 1;
        end
        1: // the second phase. this is where we let the instruction flow into the register and the fsm to decode the instruction
            begin
            //therefore, all the controler has to do is wait and turn the instruction control off.
            // this is where we compute the branch target and record it in ALU out for use in instrucitons like beq
            //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=1,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=011,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
             {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000110001100000;
            phase <= 2;
        end
        2:  // the third phase. this is where things start getting executed. we already have the register values and the instruction decoded
            begin
            unique case (curinst)
                LUI:  // Load Upper Immmediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=1,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=100,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=11
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000001001010001011;
                phase <= 0; //we are accessing the memory write in this step
                end
                AUIPC:  // Add Upper Immediate to PC
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=1,ALUsrcA=1,ALUsrcB=1,regwren=1,DMEMwren=0,immextctrl=100,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000001111010001000;
                phase <= 0;
                end
                JAL:  // Jump And Link
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=1,ALUsrcB=1,regwren=1,DMEMwren=0,immextctrl=010,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=10
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000111001000010;
                phase <= 3;
                end
                JALR:  // Jump And Link Register
                    begin
                //sets ALUout=1,ALUctrl=1010,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=10
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b110100011000000010;
                phase <= 3;
                end
                BEQ:  // Branch Equal
                    begin
                //sets ALUout=0,ALUctrl=0001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=011,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000010000001100000;
                phase <= 3; // sets to 3 not for memory access, but to evaluate what to do now that we have the zero flag
                end
                BNE:  // Branch Not Equal
                    begin
                //sets ALUout=0,ALUctrl=0001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=011,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000010000001100000;
                phase <= 3; // sets to 3 not for memory access, but to evaluate what to do now that we have the zero flag
                end
                BLT:  // Branch Less Than
                    begin
                //sets ALUout=0,ALUctrl=0001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=011,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000010000001100000;
                phase <= 3; // sets to 3 not for memory access, but to evaluate what to do now that we have the zero flag
                end
                BGE:  // Branch Greater or Equal
                    begin
                //sets ALUout=0,ALUctrl=0001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=011,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000010000001100000;
                phase <= 3; // sets to 3 not for memory access, but to evaluate what to do now that we have the zero flag
                end
                BLTU:  // Branch Less Than Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=011,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000010000001100000;
                phase <= 3; // sets to 3 not for memory access, but to evaluate what to do now that we have the zero flag
                end
                BGEU:  // Branch Greater or Equal Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=011,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000010000001100000;
                phase <= 3; // sets to 3 not for memory access, but to evaluate what to do now that we have the zero flag
                end
                LB:  // Load Byte
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000000000;
                phase <=3;
                end
                LH:  // Load Halfword
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000000000;
                phase <=3;
                end
                LW:  // Load Word
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000000000;
                phase <=3;
                end
                LBU:  // Load Byte Unsigned
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000000000;
                phase <=3;
                end
                LHU:  // Load Halfword Unsigned
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000000000;
                phase <=3;
                end
                SB:  // Store Byte
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=001,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000100000;
                phase <=3;
                end
                SH:  // Store Halfword
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=001,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000100000;
                phase <=3;
                end
                SW:  // Store Word
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=001,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000100000;
                phase <=3;
                end
                ADDI:  // Add Immediate
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000010000000000;
                phase <=4;
                end
                SLTI:  // Set Less Than Immediate
                    begin
                //sets ALUout=1,ALUctrl=1000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b110000010000000000;
                phase <=4;
                end
                SLTIU:  // Set Less Than Immediate Unsigned
                    begin
                //sets ALUout=1,ALUctrl=1001,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b110010010000000000;
                phase <=4;
                end
                XORI:  // Exclusive Or Immediate
                    begin
                //sets ALUout=1,ALUctrl=0100,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101000010000000000;
                phase <=4;
                end
                ORI:  // Or Immediate
                    begin
                //sets ALUout=1,ALUctrl=0011,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100110010000000000;
                phase <=4;
                end
                ANDI:  // And Immediate
                    begin
                //sets ALUout=1,ALUctrl=0010,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100100010000000000;
                phase <=4;
                end
                SLLI:  // Shift Left Logical Immediate
                    begin
                //sets ALUout=1,ALUctrl=0101,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101010010000000000;
                phase <=4;
                end
                SRLI:  // Shift Right Logical Immediate
                    begin
                //sets ALUout=1,ALUctrl=0110,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101100010000000000;
                phase <=4;
                end
                SRAI:  // Shift Right Arithmetic Immediate
                    begin
                //sets ALUout=1,ALUctrl=0111,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101110010000000000;
                phase <=4;
                end
                ADD:  // Add
                    begin
                //sets ALUout=1,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100000000000000000;
                phase <=4;
                end
                SUB:  // Subtract
                    begin
                //sets ALUout=1,ALUctrl=0001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100010000000000000;
                phase <=4;
                end
                SLL:  // Shift Left Logical
                    begin
                //sets ALUout=1,ALUctrl=0101,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101010000000000000;
                phase <=4;
                end
                SLT:  // Set Less Than
                    begin
                //sets ALUout=1,ALUctrl=1000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b110000000000000000;
                phase <=4;
                end
                SLTU:  // Set Less Than Unsigned
                    begin
                //sets ALUout=1,ALUctrl=1001,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b110010000000000000;
                phase <=4;
                end
                XOR:  // Exclusive Or
                    begin
                //sets ALUout=1,ALUctrl=0100,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101000000000000000;
                phase <=4;
                end
                SRL:  // Shift Right Logical
                    begin
                //sets ALUout=1,ALUctrl=0110,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101100000000000000;
                phase <=4;
                end
                SRA:  // Shift Right Arithmetic
                    begin
                //sets ALUout=1,ALUctrl=0111,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b101110000000000000;
                phase <=4;
                end
                OR:  // Or
                    begin
                //sets ALUout=1,ALUctrl=0011,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100110000000000000;
                phase <=4;
                end
                AND:  // And
                    begin
                //sets ALUout=1,ALUctrl=0010,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b100100000000000000;
                phase <=4;
                end
                ILLEGAL:  // an illegal state that shouldnt exist and only arrises from improperly decoded instrucitons
                    begin
                exception <= 1'b1;
                phase <=0;
                end
                default:
                    begin
                exception <= 1'b1;
                phase <=0;
                
                end
            endcase
        end
        3:  // the fourth phase. memory access the dmem
            begin
            unique case (curinst)
                LUI:  // Load Upper Immmediate
                    begin
                //should not exist
                phase <=0;
                end
                AUIPC:  // Add Upper Immediate to PC
                    begin
                //should not exist
                phase <=0;
                end
                JAL:  // Jump And Link
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=010,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000001011000;
                phase <= 0;//its done
                end
                JALR:  // Jump And Link Register
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=010,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000001011000;
                phase <= 0;//its done
                end
                BEQ:  // Branch Equal
                    begin
                if (ALUZero == 1) begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000011000;
                    phase<=0;
                end
                else begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000001000;
                    phase<=0;
                end
                end
                BNE:  // Branch Not Equal
                    begin
                if (ALUZero == 0) begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000011000;
                    phase<=0;
                end
                else begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000001000;
                    phase<=0;
                end
                end
                BLT:  // Branch Less Than
                    begin
                if (ALUNeg ^ ALUOver) begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000011000;
                    phase<=0;
                end
                else begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000001000;
                    phase<=0;
                end
                end
                BGE:  // Branch Greater or Equal
                    begin
                if (!(ALUNeg ^ ALUOver)) begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000011000;
                    phase<=0;
                end
                else begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000001000;
                    phase<=0;
                end
                end
                BLTU:  // Branch Less Than Unsigned
                    begin
                if (!ALUCarry) begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000011000;
                    phase<=0;
                end
                else begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000001000;
                    phase<=0;
                end
                end
                BGEU:  // Branch Greater or Equal Unsigned
                    begin
                if (ALUCarry) begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=1,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000011000;
                    phase<=0;
                end
                else begin
                    //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                     {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000000000001000;
                    phase<=0;
                end
                end
                LB:  // Load Byte
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010000000000;
                phase <= 4;
                end
                LH:  // Load Halfword
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010000000000;
                phase <= 4;
                end
                LW:  // Load Word
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010000000000;
                phase <= 4;
                end
                LBU:  // Load Byte Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010000000000;
                phase <= 4;
                end
                LHU:  // Load Halfword Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=0,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010000000000;
                phase <= 4;
                end
                SB:  // Store Byte
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=1,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010100001000;
                phase <= 0;
                end
                SH:  // Store Halfword
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=1,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010100001000;
                phase <= 0;
                end
                SW:  // Store Word
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=1,regwren=0,DMEMwren=1,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000010100001000;
                phase <= 0;
                end
                ADDI:  // Add Immediate
                    begin
                //should not exist
                phase <=4;
                end
                SLTI:  // Set Less Than Immediate
                    begin
                //should not exist
                phase <=4;
                end
                SLTIU:  // Set Less Than Immediate Unsigned
                    begin
                //should not exist
                phase <=4;
                end
                XORI:  // Exclusive Or Immediate
                    begin
                //should not exist
                phase <=4;
                end
                ORI:  // Or Immediate
                    begin
                //should not exist
                phase <=4;
                end
                ANDI:  // And Immediate
                    begin
                //should not exist
                phase <=4;
                end
                SLLI:  // Shift Left Logical Immediate
                    begin
                //should not exist
                phase <=4;
                end
                SRLI:  // Shift Right Logical Immediate
                    begin
                //should not exist
                phase <=4;
                end
                SRAI:  // Shift Right Arithmetic Immediate
                    begin
                //should not exist
                phase <=4;
                end
                ADD:  // Add
                    begin
                //should not exist
                phase <=4;
                end
                SUB:  // Subtract
                    begin
                //should not exist
                phase <=4;
                end
                SLL:  // Shift Left Logical
                    begin
                //should not exist
                phase <=4;
                end
                SLT:  // Set Less Than
                    begin
                //should not exist
                phase <=4;
                end
                SLTU:  // Set Less Than Unsigned
                    begin
                //should not exist
                phase <=4;
                end
                XOR:  // Exclusive Or
                    begin
                //should not exist
                phase <=4;
                end
                SRL:  // Shift Right Logical
                    begin
                //should not exist
                phase <=4;
                end
                SRA:  // Shift Right Arithmetic
                    begin
                //should not exist
                phase <=4;
                end
                OR:  // Or
                    begin
                //should not exist
                phase <=4;
                end
                AND:  // And
                    begin
                //should not exist
                phase <=4;
                end
                ILLEGAL:  //Illegal opperation
                    begin
                exception <= 1'b1;
                phase <=0;
                end
                default:
                    begin
                exception <= 1'b1;
                phase <=0;
                
                end
            endcase
        end
        4:  // the fifth phase. this is where we write the data back to the register
            begin
            unique case (curinst)
                LUI:  // Load Upper Immmediate
                    begin
                //should not exist
                phase <=0;
                end
                AUIPC:  // Add Upper Immediate to PC
                    begin
                //should not exist
                phase <=0;
                end
                JAL:  // Jump And Link
                    begin
                //should not exist
                phase <=0;
                end
                JALR:  // Jump And Link Register
                    begin
                //should not exist
                phase <=0;
                end
                BEQ:  // Branch Equal
                    begin
                //should not exist
                phase <=0;
                end
                BNE:  // Branch Not Equal
                    begin
                //should not exist
                phase <=0;
                end
                BLT:  // Branch Less Than
                    begin
                //should not exist
                phase <=0;
                end
                BGE:  // Branch Greater or Equal
                    begin
                //should not exist
                phase <=0;
                end
                BLTU:  // Branch Less Than Unsigned
                    begin
                //should not exist
                phase <=0;
                end
                BGEU:  // Branch Greater or Equal Unsigned
                    begin
                //should not exist
                phase <=0;
                end
                LB:  // Load Byte
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=01
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001001;
                phase <=0;
                end
                LH:  // Load Halfword
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=01
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001001;
                phase <=0;
                end
                LW:  // Load Word
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=01
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001001;
                phase <=0;
                end
                LBU:  // Load Byte Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=01
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001001;
                phase <=0;
                end
                LHU:  // Load Halfword Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=01
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001001;
                phase <=0;
                end
                SB:  // Store Byte
                    begin
                //should not exist
                phase <=0;
                end
                SH:  // Store Halfword
                    begin
                //should not exist
                phase <=0;
                end
                SW:  // Store Word
                    begin
                //should not exist
                phase <=0;
                end
                ADDI:  // Add Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SLTI:  // Set Less Than Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SLTIU:  // Set Less Than Immediate Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                XORI:  // Exclusive Or Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                ORI:  // Or Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                ANDI:  // And Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SLLI:  // Shift Left Logical Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SRLI:  // Shift Right Logical Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SRAI:  // Shift Right Arithmetic Immediate
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                ADD:  // Add
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SUB:  // Subtract
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SLL:  // Shift Left Logical
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SLT:  // Set Less Than
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SLTU:  // Set Less Than Unsigned
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                XOR:  // Exclusive Or
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SRL:  // Shift Right Logical
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                SRA:  // Shift Right Arithmetic
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                OR:  // Or
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                AND:  // And
                    begin
                //sets ALUout=0,ALUctrl=0000,ALUsel=0,ALUsrcA=0,ALUsrcB=0,regwren=1,DMEMwren=0,immextctrl=000,PCsrc=0,PCwren=1,IRctrl=0,rdsrc=00
                 {ALUout,ALUctrl,ALUsel,ALUsrcA,ALUsrcB,regwren,DMEMwren,immextctrl,PCsrc,PCwren,IRctrl,rdsrc}<= 18'b000000001000001000;
                phase <=0;
                end
                ILLEGAL:  //Illegal opperation
                    begin
                exception <= 1'b1;
                phase <=0;
                end
                default:
                    begin
                exception <= 1'b1;
                phase <=0;
                end
            endcase
        end
        default: begin
            phase <= 0;
        end
    endcase
    end
end

//combinational that determines the instruction type from the instruction
always_comb begin
    //just assume its R type
    inst_type = RTYPE;
    case(opcode[6:0])
        7'b0110011:  // R-type
            inst_type = RTYPE;
        7'b1101111:  // J-type
            inst_type = JTYPE;
        7'b0100011:  //S-type
            inst_type = STYPE;
        7'b1100111,7'b0000011,7'b0010011:  //I-type
            inst_type = ITYPE;
        7'b1100011:  //B-type
            inst_type = BTYPE;
        7'b0110111,7'b0010111:  //U-type
            inst_type = UTYPE;

    endcase
    
end
//combinational that decodes the instruction and assigns it to curinst
always_comb begin

    curinst = ILLEGAL;

    case (opcode)
        
        7'b0110111: curinst = LUI;
        7'b0010111: curinst = AUIPC;

        7'b1101111: curinst = JAL;

        7'b1100111:
            if (funct3 == 3'b000)
                curinst = JALR;

        7'b1100011:
            case (funct3)
                3'b000: curinst = BEQ;
                3'b001: curinst = BNE;
                3'b100: curinst = BLT;
                3'b101: curinst = BGE;
                3'b110: curinst = BLTU;
                3'b111: curinst = BGEU;
            endcase

        7'b0000011:
            case (funct3)
                3'b000: curinst = LB;
                3'b001: curinst = LH;
                3'b010: curinst = LW;
                3'b100: curinst = LBU;
                3'b101: curinst = LHU;
            endcase

        7'b0100011:
            case (funct3)
                3'b000: curinst = SB;
                3'b001: curinst = SH;
                3'b010: curinst = SW;
            endcase

        7'b0010011:
            case (funct3)

                3'b000: curinst = ADDI;
                3'b010: curinst = SLTI;
                3'b011: curinst = SLTIU;
                3'b100: curinst = XORI;
                3'b110: curinst = ORI;
                3'b111: curinst = ANDI;

                3'b001:
                    if (funct7 == 7'b0000000)
                        curinst = SLLI;

                3'b101:
                    case (funct7)
                        7'b0000000: curinst = SRLI;
                        7'b0100000: curinst = SRAI;
                    endcase

            endcase

        7'b0110011:
            case (funct3)

                3'b000:
                    case (funct7)
                        7'b0000000: curinst = ADD;
                        7'b0100000: curinst = SUB;
                    endcase

                3'b001:
                    if (funct7 == 7'b0000000)
                        curinst = SLL;

                3'b010:
                    if (funct7 == 7'b0000000)
                        curinst = SLT;

                3'b011:
                    if (funct7 == 7'b0000000)
                        curinst = SLTU;

                3'b100:
                    if (funct7 == 7'b0000000)
                        curinst = XOR;

                3'b101:
                    case (funct7)
                        7'b0000000: curinst = SRL;
                        7'b0100000: curinst = SRA;
                    endcase

                3'b110:
                    if (funct7 == 7'b0000000)
                        curinst = OR;

                3'b111:
                    if (funct7 == 7'b0000000)
                        curinst = AND;

            endcase
    endcase

end

endmodule