`timescale 1ns / 1ps

module tb_riscv_single_cycle;

    reg         clk;
    reg         rst_n;
    wire [31:0] pc_out;
    wire [31:0] alu_result_out;

    riscv_single_cycle #(
        .IMEM_WORDS(64),
        .DMEM_WORDS(64)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .pc_out(pc_out),
        .alu_result_out(alu_result_out)
    );

    // 100 MHz clock (10 ns period)
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Print state after NBA updates settle on each rising clock edge
    always @(posedge clk) begin
        if (rst_n) begin
            #1;
            $display("t=%0t | pc=0x%02h | inst=0x%08h | alu=0x%08h | x1=%0d x2=%0d x3=%0d x4=%0d x5=%0d x6=%0d x7=%0d",
                     $time, pc_out, dut.inst, alu_result_out,
                     dut.regs[1], dut.regs[2], dut.regs[3], dut.regs[4],
                     dut.regs[5], dut.regs[6], dut.regs[7]);
        end
    end

    integer k;
    initial begin
        // Clear memories
        for (k = 0; k < 64; k = k + 1) begin
            dut.imem[k] = 32'h00000013; // NOP: addi x0, x0, 0
            dut.dmem[k] = 32'h00000000;
        end

        // Program:
        // 0x00: addi x1, x0, 5        -> x1 = 5
        // 0x04: addi x2, x0, 12       -> x2 = 12
        // 0x08: add  x3, x1, x2       -> x3 = 17
        // 0x0C: sw   x3, 0(x0)        -> dmem[0] = 17
        // 0x10: lw   x4, 0(x0)        -> x4 = 17
        // 0x14: sub  x5, x4, x1       -> x5 = 12
        // 0x18: beq  x5, x2, +8       -> taken -> jumps to 0x20 (skips 0x1C)
        // 0x1C: addi x6, x0, 99       -> skipped
        // 0x20: addi x7, x0, 42       -> x7 = 42
        // 0x24: jal  x8, +0           -> self-loop (halt)
        dut.imem[0] = 32'h00500093;
        dut.imem[1] = 32'h00C00113;
        dut.imem[2] = 32'h002081B3;
        dut.imem[3] = 32'h00302023;
        dut.imem[4] = 32'h00002203;
        dut.imem[5] = 32'h401202B3;
        dut.imem[6] = 32'h00228463;
        dut.imem[7] = 32'h06300313;
        dut.imem[8] = 32'h02A00393;
        dut.imem[9] = 32'h0000046F;

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        // Run enough cycles to reach halt loop
        repeat (16) @(posedge clk);
        #1;

        if (dut.regs[3] !== 32'd17) $fatal(1, "x3 mismatch: got %0d, expected 17", dut.regs[3]);
        if (dut.regs[4] !== 32'd17) $fatal(1, "x4 mismatch: got %0d, expected 17", dut.regs[4]);
        if (dut.regs[5] !== 32'd12) $fatal(1, "x5 mismatch: got %0d, expected 12", dut.regs[5]);
        if (dut.regs[6] !== 32'd0)  $fatal(1, "x6 should be skipped (0), got %0d", dut.regs[6]);
        if (dut.regs[7] !== 32'd42) $fatal(1, "x7 mismatch: got %0d, expected 42", dut.regs[7]);

        $display("PASS: Single-cycle RISC-V testbench succeeded at PC=0x%0h", pc_out);
        $finish;
    end

endmodule
