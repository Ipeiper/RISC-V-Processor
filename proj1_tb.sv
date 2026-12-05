`timescale 10ns/10ns
`include "top.sv"

module proj1_tb;

    logic clk = 0;
    logic LED, RGB_R, RGB_G, RGB_B;
    // wire [31:0] x1 = u0.u1.regs[1];
    // wire [31:0] x2 = u0.u1.regs[2];
    // wire [31:0] x3 = u0.u1.regs[3];


    top u0 (
        .clk            (clk), 
        .LED            (LED), 
        .RGB_R          (RGB_R), 
        .RGB_G          (RGB_G), 
        .RGB_B          (RGB_B)
    );

    initial begin
        $dumpfile("proj1.vcd");
        $dumpvars(0, proj1_tb);
        #1000000
        $finish;
    end

    always begin
        #4
        clk = ~clk;
    end

endmodule

