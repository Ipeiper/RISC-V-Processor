module IR (
    input  logic        clk,
    input  logic        reset,
    input  logic        IRctrl,
    input  logic [31:0] inst_next,
    output logic [31:0] instruction
);
    always_ff @(posedge clk) begin
        if (reset)
            instruction <= 32'd0;
        else if (IRctrl)
            instruction <= inst_next;
    end
endmodule