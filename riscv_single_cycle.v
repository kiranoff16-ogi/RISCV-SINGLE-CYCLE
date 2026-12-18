
 //====================================================
 // 1. PROGRAM COUNTER
 //====================================================

module Program_Counter(
    input clk, areset,
    input [31:0] PC_in,
    output reg [31:0] PC_out
);

always @(posedge clk or posedge areset) begin
    if(areset)
        PC_out <= 32'b0;
    else
        PC_out <= PC_in;
end

endmodule


//====================================================
// 2. PC + 4
//====================================================

module pc_4(
    input [31:0] fromPC,
    output [31:0] nextPC
);

assign nextPC = fromPC + 32'd4;

endmodule


//====================================================
// 3. INSTRUCTION MEMORY
//====================================================

module Instruct_mem(
    input clk,
    input areset,
    input [31:0] read_address,
    output [31:0] inst_out
);

reg [31:0] I_mem [0:63];
integer k;

always @(posedge areset) begin
    for(k=0; k<64; k=k+1)
        I_mem[k] <= 32'b0;
end

assign inst_out = I_mem[read_address[7:2]];

endmodule


//====================================================
// 4. REGISTER FILE
//====================================================

module Register_file(
    input clk, areset, RegWrite,
    input [4:0] rs1, rs2, rd,
    input [31:0] write_data,
    output [31:0] read_data1, read_data2
);

reg [31:0] regs [0:31];
integer k;

always @(posedge clk or posedge areset) begin

    if(areset) begin
        for(k=0; k<32; k=k+1)
            regs[k] <= 32'b0;
    end

    else if(RegWrite && rd != 0) begin
        regs[rd] <= write_data;
    end

end

assign read_data1 = (rs1 == 0) ? 32'b0 : regs[rs1];
assign read_data2 = (rs2 == 0) ? 32'b0 : regs[rs2];

endmodule


//====================================================
// 5. IMMEDIATE EXTENDER
//====================================================

module Imm_ext(
    input [6:0] opcode,
    input [31:0] inst,
    output reg [31:0] ext
);

always @(*) begin

    case(opcode)

        // I-type (LW)
        7'b0000011:
            ext = {{20{inst[31]}}, inst[31:20]};

        // S-type (SW)
        7'b0100011:
            ext = {{20{inst[31]}},
                   inst[31:25], inst[11:7]};

        // B-type (BEQ)
        7'b1100011:
            ext = {{19{inst[31]}},
                   inst[31], inst[7],
                   inst[30:25], inst[11:8], 1'b0};

        default:
            ext = 32'b0;

    endcase

end

endmodule


//====================================================
// 6. CONTROL UNIT
//====================================================

module control_unit(
    input [6:0] inst,
    output reg branch,
    output reg memRead,
    output reg memToReg,
    output reg [1:0] ALUop,
    output reg memWrite,
    output reg ALUsrc,
    output reg RegWrite
);

always @(*) begin

    // Default values
    branch   = 0;
    memRead  = 0;
    memToReg = 0;
    ALUop    = 2'b00;
    memWrite = 0;
    ALUsrc   = 0;
    RegWrite = 0;

    case(inst)

        // R-type
        7'b0110011: begin
            ALUsrc   = 0;
            memToReg = 0;
            RegWrite = 1;
            ALUop    = 2'b10;
        end

        // LW
        7'b0000011: begin
            ALUsrc   = 1;
            memToReg = 1;
            RegWrite = 1;
            memRead  = 1;
            ALUop    = 2'b00;
        end

        // SW
        7'b0100011: begin
            ALUsrc   = 1;
            memWrite = 1;
            ALUop    = 2'b00;
        end

        // BEQ
        7'b1100011: begin
            branch = 1;
            ALUop  = 2'b01;
        end

    endcase

end

endmodule


//====================================================
// 7. ALU UNIT
//====================================================

module ALU_unit(
    input [31:0] A, B,
    input [3:0] control_in,
    output reg [31:0] ALU_res,
    output zero
);

always @(*) begin

    case(control_in)

        // AND
        4'b0000:
            ALU_res = A & B;

        // OR
        4'b0001:
            ALU_res = A | B;

        // ADD
        4'b0010:
            ALU_res = A + B;

        // SUB
        4'b0110:
            ALU_res = A - B;

        default:
            ALU_res = 32'b0;

    endcase

end

assign zero = (A == B);

endmodule


//====================================================
// 8. ALU CONTROL
//====================================================

module ALU_Control(
    input [1:0] ALUop,
    input func7,
    input [2:0] func3,
    output reg [3:0] control_out
);

always @(*) begin

    case(ALUop)

        // LW and SW: ADD
        2'b00:
            control_out = 4'b0010;

        // BEQ: SUB
        2'b01:
            control_out = 4'b0110;

        // R-type
        2'b10: begin

            case({func7,func3})

                // ADD
                4'b0_000:
                    control_out = 4'b0010;

                // SUB
                4'b1_000:
                    control_out = 4'b0110;

                // AND
                4'b0_111:
                    control_out = 4'b0000;

                // OR
                4'b0_110:
                    control_out = 4'b0001;

                default:
                    control_out = 4'b0010;

            endcase

        end

        default:
            control_out = 4'b0010;

    endcase

end

endmodule


//====================================================
// 9. DATA MEMORY
//====================================================

module data_memory(
    input clk, areset, memWrite, memRead,
    input [31:0] read_address, write_data,
    output [31:0] memData_out
);

reg [31:0] D_mem [0:63];
integer k;

always @(posedge clk or posedge areset) begin

    if(areset) begin
        for(k=0; k<64; k=k+1)
            D_mem[k] <= 32'b0;
    end

    else if(memWrite) begin
        D_mem[read_address[7:2]] <= write_data;
    end

end

assign memData_out =
    memRead ? D_mem[read_address[7:2]] : 32'b0;

endmodule


//====================================================
// 10. MULTIPLEXER 1
//====================================================

module mux1(
    input sel1,
    input [31:0] A1, B1,
    output [31:0] mux1_out
);

assign mux1_out = sel1 ? B1 : A1;

endmodule


//====================================================
// 11. MULTIPLEXER 2
//====================================================

module mux2(
    input sel2,
    input [31:0] A2, B2,
    output [31:0] mux2_out
);

assign mux2_out = sel2 ? B2 : A2;

endmodule


//====================================================
// 12. MULTIPLEXER 3
//====================================================

module mux3(
    input sel3,
    input [31:0] A3, B3,
    output [31:0] mux3_out
);

assign mux3_out = sel3 ? B3 : A3;

endmodule


//====================================================
// 13. AND LOGIC
//====================================================

module and_logic(
    input branch, zero,
    output and_out
);

assign and_out = branch & zero;

endmodule


//====================================================
// 14. ADDER
//====================================================

module adder(
    input [31:0] in1, in2,
    output [31:0] sum_out
);

assign sum_out = in1 + in2;

endmodule


//====================================================
// 15. TOP MODULE
//====================================================

module top(input clk, areset);
wire [31:0] PC_top, inst_top;
wire [31:0] rd1_top, rd2_top, ext_top;
wire [31:0] mux1_top, sum_out_top, nextToPc_top;
wire [31:0] PC_in_top, address_top;
wire [31:0] memData_top, WriteBack_top;

wire regWrite_top, ALUsrc_top, branch_top;
wire zero_top, sel2_top, memToReg_top;
wire memWrite_top, memRead_top;

wire [1:0] ALUop_top;
wire [3:0] control_top;


// PC
Program_Counter pc(
    clk, areset, PC_in_top, PC_top
);


// PC + 4
pc_4 pc4(
    PC_top, nextToPc_top
);


// Instruction Memory
Instruct_mem intmem(
    clk, areset, PC_top, inst_top
);


// Register File
Register_file rf(
    clk, areset, regWrite_top,
    inst_top[19:15],
    inst_top[24:20],
    inst_top[11:7],
    WriteBack_top,
    rd1_top,
    rd2_top
);


// Immediate Extender
Imm_ext imex(
    inst_top[6:0],
    inst_top,
    ext_top
);


// Control Unit
control_unit cu(
    inst_top[6:0],
    branch_top,
    memRead_top,
    memToReg_top,
    ALUop_top,
    memWrite_top,
    ALUsrc_top,
    regWrite_top
);


// ALU Control
ALU_Control ac(
    ALUop_top,
    inst_top[30],
    inst_top[14:12],
    control_top
);


// ALU input MUX
mux1 m1(
    ALUsrc_top,
    rd2_top,
    ext_top,
    mux1_top
);


// ALU
ALU_unit au(
    rd1_top,
    mux1_top,
    control_top,
    address_top,
    zero_top
);


// Branch target adder
adder ad(
    PC_top,
    ext_top,
    sum_out_top
);


// Branch AND logic
and_logic andg(
    branch_top,
    zero_top,
    sel2_top
);


// Next PC MUX
mux2 add_mux(
    sel2_top,
    nextToPc_top,
    sum_out_top,
    PC_in_top
);


// Data Memory
data_memory dm(
    clk,
    areset,
    memWrite_top,
    memRead_top,
    address_top,
    rd2_top,
    memData_top
);


// Writeback MUX
mux3 mem_mux(
    memToReg_top,
    address_top,
    memData_top,
    WriteBack_top
);

endmodule
