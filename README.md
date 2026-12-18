# Single-Cycle RISC-V Processor

## Overview
A modular 32-bit single-cycle RISC-V processor designed using Verilog HDL. The project implements a basic processor datapath and control unit, supporting arithmetic, logical, load/store and conditional branch instructions.

## Features
- 32-bit single-cycle processor architecture
- Program Counter and PC + 4 logic
- 32 × 32-bit register file (x0 hardwired to zero)
- Instruction memory (64 × 32-bit)
- Data memory (64 × 32-bit)
- Immediate generation for I-type, S-type and B-type instructions
- Modular ALU and control unit
- Conditional branching using BEQ

## Supported Instructions

| Instruction Type | Instructions |
|---|---|
| R-type | ADD, SUB, AND, OR |
| Load | LW |
| Store | SW |
| Branch | BEQ |

**Note:** This project implements a subset of the RV32I instruction set, not the complete RV32I specification.

## Architecture

The processor consists of the following modules:

1. Program Counter
2. PC + 4 Adder
3. Instruction Memory
4. Register File
5. Immediate Extender
6. Main Control Unit
7. ALU Control
8. ALU
9. Data Memory
10. Multiplexers
11. Branch Decision Logic

## Testbench

A Verilog testbench (`top_tb`) is used to simulate the processor.

The testbench:
- Generates the clock and reset signals.
- Initializes register values.
- Loads instructions into instruction memory.
- Simulates arithmetic, logical, load/store and branch operations.
- Displays final register values and data memory contents.

### Test Instructions

- ADD x3, x1, x2
- SUB x4, x1, x2
- AND x5, x1, x2
- OR x6, x1, x2
- SW x3, 0(x0)
- LW x7, 0(x0)
- BEQ x3, x6, +8
- ADD x8, x1, x1 (skipped due to branch)
- ADD x9, x1, x2

Initial register values:
- x1 = 10
- x2 = 5

The testbench displays the final register values and memory contents for simulation observation. It is not yet an automated self-checking testbench.

## Tools Used
- Verilog HDL
- ModelSim

## Future Improvements
- Extend support for additional RV32I instructions.
- Add more branch and immediate instruction tests.
- Develop a self-checking testbench using SystemVerilog.
