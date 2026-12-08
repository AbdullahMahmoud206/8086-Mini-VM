# 8086-Mini-VM

**A Custom 16-bit Mini Virtual Machine Implemented in 8086 Assembly**

MiniVM-16 is an educational project that simulates a lightweight 16-bit virtual CPU using Intel 8086 Assembly language.

The project explores fundamental computer architecture concepts, including instruction decoding, virtual registers, memory management, arithmetic operations, and program execution.

> **Project status:** MVP Implemented (Core ISA, Fetch-Decode-Execute Loop, and Bounds Validation).

## Overview

The goal of this project is to build a small virtual machine that executes its own custom instruction set independently of the native 8086 instruction set.

The 8086 processor executes the emulator, while MiniVM-16 maintains its own virtual CPU state and interprets a separate sequence of virtual bytecode instructions.

The virtual machine is built around the following components:

- A custom variable-length instruction set architecture (ISA).
- Four 16-bit virtual general-purpose registers (`R0`–`R3`).
- A 16-bit virtual instruction pointer (`IP`).
- A 256-byte virtual data memory (`00h`–`FFh`).
- A fetch-decode-execute cycle with runtime bounds and opcode validation.
- Basic arithmetic, memory access, and control-flow instructions.

## Objectives

- Understand how instruction decoding and execution work at the byte level.
- Implement a virtual CPU in 8086 Assembly.
- Design and document a custom instruction encoding format.
- Simulate virtual registers, status flags, and memory.
- Implement arithmetic operations and conditional/unconditional jumps.
- Verify the virtual machine using embedded bytecode test programs.

## Architecture

The virtual machine follows a five-step execution cycle:

1. **Fetch:** Read the next instruction byte at `IP` from the virtual program buffer and increment `IP`.
2. **Decode:** Identify the opcode and fetch the required register, immediate, or address operands.
3. **Execute:** Perform the operation on virtual registers or virtual data memory.
4. **Update state:** Update `IP` (on jumps) and the virtual Zero Flag (`ZF`) after arithmetic operations.
5. **Repeat:** Continue until `HLT` (`FFh`) is executed or a runtime validation error occurs.

### Virtual CPU Specification

| Component | Specification |
|---|---|
| Word size | 16 bits (little-endian) |
| Virtual registers | `R0` (`00h`), `R1` (`01h`), `R2` (`02h`), `R3` (`03h`) |
| Register width | 16 bits |
| Virtual data memory | 256 bytes (word access valid at offsets `00h`–`FEh`) |
| Virtual instruction pointer | 16-bit byte offset (`IP`) |
| Status flag | Zero Flag (`ZF`: `1` if last ALU result is zero, else `0`) |
| Instruction encoding | Opcode-based, variable-length (1 to 4 bytes) |

## Instruction Set & Encoding

All 16-bit immediate values and jump target addresses are encoded in **little-endian** byte order (`low byte`, `high byte`).

### Implemented MVP Instructions

| Opcode | Mnemonic | Byte Format | Length | Description |
|---|---|---|---|---|
| `01h` | `MOVI dst, imm16` | `[01h] [dst] [imm_lo] [imm_hi]` | 4 bytes | Load 16-bit immediate value into `R[dst]` |
| `02h` | `MOV dst, src` | `[02h] [dst] [src]` | 3 bytes | Copy `R[src]` into `R[dst]` |
| `03h` | `ADD dst, src` | `[03h] [dst] [src]` | 3 bytes | `R[dst] = R[dst] + R[src]`, updates `ZF` |
| `04h` | `SUB dst, src` | `[04h] [dst] [src]` | 3 bytes | `R[dst] = R[dst] - R[src]`, updates `ZF` |
| `05h` | `LOAD dst, addr8` | `[05h] [dst] [addr8]` | 3 bytes | Load 16-bit word from `MEM[addr8]` into `R[dst]` |
| `06h` | `STORE addr8, src` | `[06h] [addr8] [src]` | 3 bytes | Store 16-bit word from `R[src]` into `MEM[addr8]` |
| `07h` | `JMP target16` | `[07h] [addr_lo] [addr_hi]` | 3 bytes | Set `IP = target16` |
| `08h` | `JZ target16` | `[08h] [addr_lo] [addr_hi]` | 3 bytes | Set `IP = target16` if `ZF == 1` |
| `FFh` | `HLT` | `[FFh]` | 1 byte | Halt virtual machine execution and dump CPU state |

### Planned Instructions

| Opcode | Mnemonic | Description |
|---|---|---|
| `09h` | `AND` | Bitwise AND between two registers |
| `0Ah` | `OR` | Bitwise OR between two registers |
| `0Bh` | `XOR` | Bitwise XOR between two registers |

## Technology Stack

- **Assembly language:** Intel 8086 Assembly
- **Development environment:** EMU8086
- **Version control:** Git & GitHub

## Project Structure

```text
MiniVM-16/
├── src/
│   └── main.asm
└── README.md
```

## Getting Started

### Requirements

- **EMU8086** installed on Windows.
- Basic familiarity with Intel 8086 Assembly and hexadecimal notation.

### Running the Project

1. Clone or download this repository.
2. Open `src/main.asm` in **EMU8086**.
3. Click **Emulate** to assemble and load the program.
4. Click **Run** to execute the embedded virtual bytecode program.
5. Inspect the console output for execution status and the final virtual CPU register/memory dump.

### Expected MVP Output

Running the default program in `src/main.asm` computes `10 + 20 = 30`, stores `30` (`0x001E`) at `MEM[10h]`, loops 3 times adding `20` to `R0` (`0x005A`), reloads `MEM[10h]` into `R1`, and halts:

```text
=== MiniVM-16 Execution Started ===

[VM HALTED] Execution completed successfully.

--- Virtual CPU State Dump ---
R0: 0x005A  R1: 0x001E  R2: 0x0000  R3: 0x0001
IP: 0x0026  ZF: 1  MEM[10h]: 0x001E
```

## Error Handling & Validation

The VM validates instructions at runtime and halts safely with an error message if any of the following occur:

- **Invalid Opcode:** Encountering an undefined opcode byte.
- **Invalid Register Index:** Any register operand outside `00h`–`03h`.
- **Out-of-Bounds Access:** Truncated instructions at the end of `V_PROG`, jump targets outside program bounds, or 16-bit memory accesses beyond `FEh`.

## Roadmap

- [x] Define the virtual CPU architecture and instruction encoding.
- [x] Implement virtual registers, flags, and 256-byte data memory.
- [x] Implement the fetch-decode-execute cycle.
- [x] Implement `MOVI`, `MOV`, `ADD`, and `SUB`.
- [x] Implement `LOAD` and `STORE` for 16-bit virtual memory access.
- [x] Implement `JMP` and `JZ` control flow.
- [x] Implement `HLT`, runtime error handling, and CPU state dump output.
- [ ] Implement bitwise operations (`AND`, `OR`, `XOR`).
- [ ] Expand test programs covering edge cases and fault conditions.
- [ ] Capture EMU8086 execution screenshots for final submission.

## Limitations

MiniVM-16 is an educational simulator rather than a hardware-level CPU emulator. Virtual programs are currently assembled manually into bytecode arrays inside `src/main.asm`, and virtual memory is limited to 256 bytes without a hardware stack.

## Academic Context

Developed as a semester project for an 8086 Assembly Language course to demonstrate CPU architecture, custom ISA design, instruction decoding, and low-level memory management.