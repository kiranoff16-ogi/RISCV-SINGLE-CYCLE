
`timescale 1ns/1ps

module top_tb;

    reg clk;
    reg areset;

    // DUT
    top dut (
        .clk(clk),
        .areset(areset)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Reset and instruction initialization
    initial begin
        areset = 1;

        #12;
        areset = 0;

        // Initial register values
        dut.rf.regs[1] = 10;
        dut.rf.regs[2] = 5;

        // Instructions
        dut.intmem.I_mem[0] = 32'h002081B3; // ADD x3,x1,x2
        dut.intmem.I_mem[1] = 32'h40208233; // SUB x4,x1,x2
        dut.intmem.I_mem[2] = 32'h0020F2B3; // AND x5,x1,x2
        dut.intmem.I_mem[3] = 32'h0020E333; // OR  x6,x1,x2
        dut.intmem.I_mem[4] = 32'h00302023; // SW  x3,0(x0)
        dut.intmem.I_mem[5] = 32'h00002383; // LW  x7,0(x0)
        dut.intmem.I_mem[6] = 32'h00618463; // BEQ x3,x6,+8
        dut.intmem.I_mem[7] = 32'h00108433; // ADD x8,x1,x1 (skipped)
        dut.intmem.I_mem[8] = 32'h002084B3; // ADD x9,x1,x2

        // Let processor execute
        #88;

        $display("--------------------------------");
        $display("       FINAL REGISTER VALUES");
        $display("--------------------------------");

        $display("x1 = %d", dut.rf.regs[1]);
        $display("x2 = %d", dut.rf.regs[2]);
        $display("x3 = %d", dut.rf.regs[3]);
        $display("x4 = %d", dut.rf.regs[4]);
        $display("x5 = %d", dut.rf.regs[5]);
        $display("x6 = %d", dut.rf.regs[6]);
        $display("x7 = %d", dut.rf.regs[7]);
        $display("x8 = %d", dut.rf.regs[8]);
        $display("x9 = %d", dut.rf.regs[9]);

        $display("Memory[0] = %d", dut.dm.D_mem[0]);

        $display("--------------------------------");
        $display("SIMULATION FINISHED");
        $finish;
    end

endmodule



