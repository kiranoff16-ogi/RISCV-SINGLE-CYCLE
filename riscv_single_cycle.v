`timescale 1ns / 1ps

module riscv_single_cycle #(
    parameter IMEM_WORDS = 256,
    parameter DMEM_WORDS = 256
)(
    input  wire        clk,
    input  wire        rst_n,
    output wire [31:0] pc_out,
    output wire [31:0] alu_result_out
);

    // ---------------------------------------------------------
    // Program Counter & Instruction Fetch
    // ---------------------------------------------------------
    reg  [31:0] pc;
    wire [31:0] pc_plus_4 = pc + 32'd4;
    wire [31:0] inst;

    reg [31:0] imem [0:IMEM_WORDS-1];
    assign inst = imem[pc[31:2]]; // Word-aligned PC

    // ---------------------------------------------------------
    // Instruction Fields
    // ---------------------------------------------------------
    wire [6:0] opcode = inst[6:0];
    wire [4:0] rd     = inst[11:7];
    wire [2:0] funct3 = inst[14:12];
    wire [4:0] rs1    = inst[19:15];
    wire [4:0] rs2    = inst[24:20];
    wire [6:0] funct7 = inst[31:25];

    // ---------------------------------------------------------
    // Immediate Generator (I, S, B, U, J)
    // ---------------------------------------------------------
    wire [31:0] imm_i = {{20{inst[31]}}, inst[31:20]};
    wire [31:0] imm_s = {{20{inst[31]}}, inst[31:25], inst[11:7]};
    wire [31:0] imm_b = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};
    wire [31:0] imm_u = {inst[31:12], 12'b0};
    wire [31:0] imm_j = {{11{inst[31]}}, inst[19:12], inst[20], inst[30:21], 1'b0};

    reg [31:0] imm_ext;
    always @(*) begin
        case (opcode)
            7'b0010011, // OP-IMM (addi, etc.)
            7'b0000011: // LOAD (lw)
                imm_ext = imm_i;
            7'b0100011: // STORE (sw)
                imm_ext = imm_s;
            7'b1100011: // BRANCH (beq, bne)
                imm_ext = imm_b;
            7'b0110111: // LUI
                imm_ext = imm_u;
            7'b1101111: // JAL
                imm_ext = imm_j;
            default:
                imm_ext = 32'b0;
        endcase
    end

    // ---------------------------------------------------------
    // Main Control Unit
    // ---------------------------------------------------------
    reg       reg_write;
    reg       alu_src_b;     // 0: rs2, 1: imm_ext
    reg       mem_write;
    reg [1:0] result_src;    // 00: ALU, 01: Mem, 10: PC+4
    reg       branch;
    reg       jump;
    reg [1:0] alu_op;        // 00: add/load/store, 01: branch sub, 10: R/I-type, 11: pass imm (LUI)

    always @(*) begin
        reg_write  = 1'b0;
        alu_src_b  = 1'b0;
        mem_write  = 1'b0;
        result_src = 2'b00;
        branch     = 1'b0;
        jump       = 1'b0;
        alu_op     = 2'b00;

        case (opcode)
            7'b0110011: begin // R-type
                reg_write  = 1'b1;
                alu_src_b  = 1'b0;
                result_src = 2'b00;
                alu_op     = 2'b10;
            end
            7'b0010011: begin // I-type ALU
                reg_write  = 1'b1;
                alu_src_b  = 1'b1;
                result_src = 2'b00;
                alu_op     = 2'b10;
            end
            7'b0000011: begin // LW
                reg_write  = 1'b1;
                alu_src_b  = 1'b1;
                result_src = 2'b01;
                alu_op     = 2'b00;
            end
            7'b0100011: begin // SW
                alu_src_b  = 1'b1;
                mem_write  = 1'b1;
                alu_op     = 2'b00;
            end
            7'b1100011: begin // BRANCH
                alu_src_b  = 1'b0;
                branch     = 1'b1;
                alu_op     = 2'b01;
            end
            7'b0110111: begin // LUI
                reg_write  = 1'b1;
                alu_src_b  = 1'b1;
                result_src = 2'b00;
                alu_op     = 2'b11;
            end
            7'b1101111: begin // JAL
                reg_write  = 1'b1;
                result_src = 2'b10;
                jump       = 1'b1;
            end
            default: ;
        endcase
    end

    // ---------------------------------------------------------
    // Register File (x0 hardwired to 0)
    // ---------------------------------------------------------
    reg  [31:0] regs [0:31];
    wire [31:0] rd1 = (rs1 == 5'd0) ? 32'd0 : regs[rs1];
    wire [31:0] rd2 = (rs2 == 5'd0) ? 32'd0 : regs[rs2];

    reg  [31:0] write_back_data;
    wire [31:0] alu_result;
    wire [31:0] mem_rdata;

    always @(*) begin
        case (result_src)
            2'b00:   write_back_data = alu_result;
            2'b01:   write_back_data = mem_rdata;
            2'b10:   write_back_data = pc_plus_4;
            default: write_back_data = alu_result;
        endcase
    end

    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (i = 0; i < 32; i = i + 1) begin
                regs[i] <= 32'd0;
            end
        end else if (reg_write && (rd != 5'd0)) begin
            regs[rd] <= write_back_data;
        end
    end

    // ---------------------------------------------------------
    // ALU Control & ALU
    // ---------------------------------------------------------
    localparam [3:0]
        ALU_ADD    = 4'b0000,
        ALU_SUB    = 4'b0001,
        ALU_AND    = 4'b0010,
        ALU_OR     = 4'b0011,
        ALU_XOR    = 4'b0100,
        ALU_SLT    = 4'b0101,
        ALU_SLTU   = 4'b0110,
        ALU_PASS_B = 4'b0111;

    reg [3:0] alu_ctrl;
    always @(*) begin
        alu_ctrl = ALU_ADD;
        case (alu_op)
            2'b00: alu_ctrl = ALU_ADD;
            2'b01: alu_ctrl = ALU_SUB;
            2'b11: alu_ctrl = ALU_PASS_B;
            2'b10: begin
                case (funct3)
                    3'b000: alu_ctrl = ((opcode == 7'b0110011) && (funct7 == 7'b0100000)) ? ALU_SUB : ALU_ADD;
                    3'b111: alu_ctrl = ALU_AND;
                    3'b110: alu_ctrl = ALU_OR;
                    3'b100: alu_ctrl = ALU_XOR;
                    3'b010: alu_ctrl = ALU_SLT;
                    3'b011: alu_ctrl = ALU_SLTU;
                    default: alu_ctrl = ALU_ADD;
                endcase
            end
            default: alu_ctrl = ALU_ADD;
        endcase
    end

    wire [31:0] src_a = rd1;
    wire [31:0] src_b = alu_src_b ? imm_ext : rd2;

    reg [31:0] alu_out_reg;
    always @(*) begin
        case (alu_ctrl)
            ALU_ADD:    alu_out_reg = src_a + src_b;
            ALU_SUB:    alu_out_reg = src_a - src_b;
            ALU_AND:    alu_out_reg = src_a & src_b;
            ALU_OR:     alu_out_reg = src_a | src_b;
            ALU_XOR:    alu_out_reg = src_a ^ src_b;
            ALU_SLT:    alu_out_reg = ($signed(src_a) < $signed(src_b)) ? 32'd1 : 32'd0;
            ALU_SLTU:   alu_out_reg = (src_a < src_b) ? 32'd1 : 32'd0;
            ALU_PASS_B: alu_out_reg = src_b;
            default:    alu_out_reg = 32'd0;
        endcase
    end
    assign alu_result = alu_out_reg;

    wire zero = (alu_result == 32'd0);
    wire branch_taken = branch && (
        (funct3 == 3'b000 && zero)  || // beq
        (funct3 == 3'b001 && !zero)    // bne
    );

    wire [31:0] pc_target = pc + imm_ext;
    wire [31:0] pc_next   = (jump || branch_taken) ? pc_target : pc_plus_4;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pc <= 32'd0;
        else
            pc <= pc_next;
    end

    // ---------------------------------------------------------
    // Data Memory (Word-aligned)
    // ---------------------------------------------------------
    reg [31:0] dmem [0:DMEM_WORDS-1];
    assign mem_rdata = dmem[alu_result[31:2]];

    always @(posedge clk) begin
        if (mem_write) begin
            dmem[alu_result[31:2]] <= rd2;
        end
    end

    assign pc_out         = pc;
    assign alu_result_out = alu_result;

endmodule
