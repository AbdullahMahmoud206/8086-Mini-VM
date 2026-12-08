# 8086-Mini-VM

**A Custom 16-bit Mini Virtual Machine & Interactive Assembler Implemented in 8086 Assembly**

MiniVM-16 is an educational project that simulates a lightweight 16-bit virtual CPU alongside a built-in interactive console assembler and execution monitor written in Intel 8086 Assembly language.

The project explores fundamental computer architecture and systems programming concepts, including lexical parsing, decimal/hexadecimal literal evaluation, bytecode encoding, instruction decoding, virtual registers, memory management, arithmetic/bitwise operations, and control-flow execution.

> **Project status:** Full Core ISA, Interactive Assembler, and Monitor Commands Implemented.

## Overview

MiniVM-16 allows users to write custom assembly instructions directly in the console at runtime, inspect or reset assembled bytecode using monitor commands, and execute the resulting program independently of the native 8086 instruction set.

The 8086 processor runs the host assembler and interpreter, while MiniVM-16 maintains its own isolated virtual CPU state and memory space.

The system is built around the following components:

* An interactive console **Mini-Assembler & Monitor** with live hexadecimal byte-offset prompts (`0000> `).

* A complete 12-instruction variable-length Instruction Set Architecture (ISA).

* Support for both **decimal** (`10`) and **hexadecimal** (`0Ah` or `0x0A`) immediate and address literals.

* Four 16-bit virtual general-purpose registers (`R0`–`R3`).

* A 16-bit virtual instruction pointer (`IP`) and Zero Flag (`ZF`).

* A 256-byte virtual program buffer (`V_PROG`) and 256-byte virtual data memory (`V_MEM`).

* A fetch-decode-execute cycle with both assemble-time syntax validation and runtime bounds checking.

## Objectives

* Understand how assembly mnemonics and numeric literals translate into variable-length machine bytecode.

* Implement a virtual CPU and instruction decoder in 8086 Assembly.

* Design and document a custom little-endian instruction encoding format.

* Simulate virtual registers, status flags, and isolated data memory.

* Implement arithmetic, bitwise logic, memory access, and conditional/unconditional jump instructions.

* Provide built-in monitor commands (`DEMO`, `LIST`, `CLEAR`, `RUN`) for rapid testing and live demonstrations.

## Architecture

Execution is divided into two distinct phases:

### Phase 1: Interactive Assembly & Monitor Mode

1. **Prompt:** Display the current bytecode offset (`XXXX> `) and read an input line via DOS buffered input (`INT 21h / AH=0Ah`).

2. **Monitor Dispatch:** Execute session commands (`DEMO`, `LIST`, `CLEAR`, `RUN`) or proceed to instruction parsing.

3. **Parse & Validate:** Normalize input to uppercase, match the instruction mnemonic, and validate register names (`R0`–`R3`) and numeric operands (decimal or hex).

4. **Emit Bytecode:** Append the opcode and little-endian operand bytes into `V_PROG` and advance `PROG_LEN`.

### Phase 2: Fetch-Decode-Execute Cycle

1. **Reset State:** On `RUN`, initialize `R0`–`R3`, `IP`, `ZF`, and `V_MEM` to zero before execution begins.

2. **Fetch:** Read the next instruction byte at `IP` from `V_PROG` and increment `IP`.

3. **Decode:** Identify the opcode and fetch the required register, immediate, or address operands.

4. **Execute:** Perform the operation on virtual registers or virtual data memory.

5. **Update State:** Update `IP` (on jumps) and the virtual Zero Flag (`ZF`) after arithmetic and bitwise operations.

6. **Dump State:** Upon `HLT` (`FFh`) or a runtime fault, print all registers, `IP`, `ZF`, and a 32-byte hex dump of `V_MEM` (`00h`–`1Fh`).

### Virtual CPU Specification

| Component | Specification |
| --- | --- |
| Word size | 16 bits (little-endian) |
| Virtual registers | `R0` (`00h`), `R1` (`01h`), `R2` (`02h`), `R3` (`03h`) |
| Register width | 16 bits |
| Virtual program buffer | 256 bytes (`00h`–`FFh`) |
| Virtual data memory | 256 bytes (16-bit word access valid at offsets `00h`–`FEh`) |
| Virtual instruction pointer | 16-bit byte offset (`IP`) |
| Status flag | Zero Flag (`ZF`: `1` if last ALU result is zero, else `0`) |
| Instruction encoding | Opcode-based, variable-length (1 to 4 bytes) |

## Instruction Set & Encoding

Numeric operands (`imm16`, `target16`, and `addr8`) can be written in **decimal** (e.g., `10`, `255`) or **hexadecimal** using either a `h` suffix (`0Ah`, `10h`) or `0x` prefix (`0x0A`, `0x10`). All 16-bit values are encoded in **little-endian** byte order (`low byte`, `high byte`).

### Implemented Instructions

| Opcode | Assembly Syntax | Byte Format | Length | Description |
| --- | --- | --- | --- | --- |
| `01h` | `MOVI Rd, imm16` | `[01h] [dst] [imm_lo] [imm_hi]` | 4 bytes | Load 16-bit immediate into `R[dst]` |
| `02h` | `MOV Rd, Rs` | `[02h] [dst] [src]` | 3 bytes | Copy `R[src]` into `R[dst]` |
| `03h` | `ADD Rd, Rs` | `[03h] [dst] [src]` | 3 bytes | `R[dst] = R[dst] + R[src]`, updates `ZF` |
| `04h` | `SUB Rd, Rs` | `[04h] [dst] [src]` | 3 bytes | `R[dst] = R[dst] - R[src]`, updates `ZF` |
| `05h` | `LOAD Rd, addr8` | `[05h] [dst] [addr8]` | 3 bytes | Load 16-bit word from `MEM[addr8]` into `R[dst]` |
| `06h` | `STORE addr8, Rs` | `[06h] [addr8] [src]` | 3 bytes | Store 16-bit word from `R[src]` into `MEM[addr8]` |
| `07h` | `JMP target16` | `[07h] [addr_lo] [addr_hi]` | 3 bytes | Set `IP = target16` |
| `08h` | `JZ target16` | `[08h] [addr_lo] [addr_hi]` | 3 bytes | Set `IP = target16` if `ZF == 1` |
| `09h` | `AND Rd, Rs` | `[09h] [dst] [src]` | 3 bytes | `R[dst] = R[dst] & R[src]`, updates `ZF` |
| `0Ah` | `OR Rd, Rs` | `[0Ah] [dst] [src]` | 3 bytes | `R[dst] = R[dst] \| R[src]`, updates `ZF` |
| `0Bh` | `XOR Rd, Rs` | `[0Bh] [dst] [src]` | 3 bytes | `R[dst] = R[dst] ^ R[src]`, updates `ZF` |
| `FFh` | `HLT` | `[FFh]` | 1 byte | Halt virtual machine execution and dump CPU/memory state |

### Interactive Monitor Commands

| Command | Description |
| --- | --- |
| `DEMO` | Load the built-in 38-byte demonstration program into `V_PROG` |
| `LIST` | Display the currently assembled bytecode in `V_PROG` with hex offsets |
| `CLEAR` | Reset `PROG_LEN` to `0` and clear the program buffer |
| `RUN` | Reset virtual CPU/memory state and execute the assembled program |

## Technology Stack

* **Assembly language:** Intel 8086 Assembly

* **Development environment:** EMU8086

* **Version control:** Git & GitHub

## Project Structure

```text
MiniVM-16/
├── src/
│   └── main.asm
└── README.md
```

## Getting Started

### Requirements

* **EMU8086** installed on Windows.

* Basic familiarity with Intel 8086 Assembly and hexadecimal notation.

### Running the Project

1. Clone or download this repository.

2. Open `src/main.asm` in **EMU8086**.

3. Click **Emulate** to assemble and load the program.

4. Click **Run** to launch the interactive Mini-Assembler console.

5. Type custom instructions (e.g., `MOVI R0, 10`) or type `DEMO` to load the built-in sample program.

6. Type `RUN` and press **Enter** to execute the program and inspect the final CPU registers and memory dump.

### Quick Demo Walkthrough

#### Option A: Using the Built-in `DEMO` Command

```text
0000> DEMO
  [DEMO LOADED] 38 bytes ready. Type LIST or RUN.
0026> RUN

=== MiniVM-16 Execution Started ===
[VM HALTED] Execution completed successfully.

--- Virtual CPU State Dump ---
R0: 0x005A  R1: 0x001E  R2: 0x0000  R3: 0x0001
IP: 0x0026  ZF: 1
--- Virtual Memory (00h - 1Fh) ---
00: 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
10: 1E 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

#### Option B: Writing Custom Assembly Instructions

```text
0000> MOVI R0, 15
  [OK]
0004> MOVI R1, 0Ah
  [OK]
0008> AND R0, R1
  [OK]
000B> STORE 04h, R0
  [OK]
000E> HLT
  [OK]
000F> RUN

=== MiniVM-16 Execution Started ===
[VM HALTED] Execution completed successfully.

--- Virtual CPU State Dump ---
R0: 0x000A  R1: 0x000A  R2: 0x0000  R3: 0x0000
IP: 0x000F  ZF: 0
--- Virtual Memory (00h - 1Fh) ---
00: 00 00 00 00 0A 00 00 00 00 00 00 00 00 00 00 00
10: 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00
```

## Error Handling & Validation

The system enforces both **assemble-time** and **runtime** checks:

* **Syntax & Operand Validation:** Rejects unknown mnemonics, invalid register names, out-of-range numeric literals (`> 65535` for 16-bit or `> 255` for 8-bit), or trailing garbage tokens without advancing `PROG_LEN`.

* **Buffer Capacity Check:** Prevents assembling beyond the 256-byte `V_PROG` limit and blocks `RUN` or `LIST` when `PROG_LEN == 0`.

* **Runtime Bounds & Opcode Validation:** Halts safely if `IP` runs past `PROG_LEN`, a jump targets an out-of-range offset, or a 16-bit memory operation exceeds `FEh`.

## Roadmap

* [x] Define the virtual CPU architecture and instruction encoding.

* [x] Implement virtual registers, flags, and 256-byte data memory.

* [x] Implement the fetch-decode-execute cycle.

* [x] Implement `MOVI`, `MOV`, `ADD`, and `SUB`.

* [x] Implement bitwise operations (`AND`, `OR`, `XOR`).

* [x] Implement `LOAD` and `STORE` for 16-bit virtual memory access.

* [x] Implement `JMP` and `JZ` control flow.

* [x] Implement `HLT`, runtime error handling, and full CPU/memory dump output.

* [x] Implement interactive console Mini-Assembler with decimal/hex literals and monitor commands (`DEMO`, `LIST`, `CLEAR`, `RUN`).

* [ ] Add symbolic label resolution or step-by-step execution trace mode.

* [ ] Capture EMU8086 execution screenshots for final submission.

## Limitations

MiniVM-16 is an educational simulator rather than a hardware-level CPU emulator. The single-pass interactive assembler uses numeric byte offsets rather than symbolic labels for jump targets, and virtual memory is limited to 256 bytes without a hardware stack.

## Academic Context

Developed as a semester project for an 8086 Assembly Language course to demonstrate CPU architecture, custom ISA design, lexical parsing, instruction decoding, and low-level memory management.