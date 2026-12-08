; ============================================================================
; MiniVM-16 - 16-bit Custom Virtual Machine & Interactive Assembler
; File: src/main.asm
; Target Environment: EMU8086
; ============================================================================

.MODEL SMALL
.STACK 100h

.DATA
    ; --- Virtual CPU State ---
    V_REGS      DW 4 DUP(0)         ; R0, R1, R2, R3 (16-bit each)
    V_IP        DW 0                ; Virtual Instruction Pointer
    V_ZF        DB 0                ; Virtual Zero Flag (0 or 1)
    V_MEM       DB 256 DUP(0)       ; 256-byte Virtual Data Memory
    V_PROG      DB 256 DUP(0)       ; 256-byte Virtual Program Buffer
    PROG_LEN    DW 0                ; Assembled program size in bytes

    ; --- Built-in Demo Program (38 bytes) for Quick Presentation ---
    DEMO_PROG   DB 01h, 00h, 0Ah, 00h   ; 00h: MOVI R0, 10
                DB 01h, 01h, 14h, 00h   ; 04h: MOVI R1, 20
                DB 03h, 00h, 01h        ; 08h: ADD  R0, R1      (R0 = 30)
                DB 06h, 10h, 00h        ; 0Bh: STORE 10h, R0    (MEM[10h] = 30)
                DB 01h, 02h, 03h, 00h   ; 0Eh: MOVI R2, 3       (Loop counter = 3)
                DB 01h, 03h, 01h, 00h   ; 12h: MOVI R3, 1       (Step = 1)
                DB 08h, 22h, 00h        ; 16h: JZ   22h         (Exit if ZF == 1)
                DB 03h, 00h, 01h        ; 19h: ADD  R0, R1      (R0 += 20)
                DB 04h, 02h, 03h        ; 1Ch: SUB  R2, R3      (R2 -= 1, sets ZF)
                DB 07h, 16h, 00h        ; 1Fh: JMP  16h         (Repeat loop)
                DB 05h, 01h, 10h        ; 22h: LOAD R1, 10h     (R1 = MEM[10h])
                DB 0FFh                 ; 25h: HLT
    DEMO_LEN    EQU $ - DEMO_PROG

    ; --- DOS Buffered Input (INT 21h / AH=0Ah) ---
    IN_BUF      DB 40               ; Max characters
                DB 0                ; Actual characters read
                DB 40 DUP(0)        ; Input buffer

    ; --- Mnemonics & Monitor Commands (Null-terminated) ---
    STR_MOVI    DB 'MOVI', 0
    STR_MOV     DB 'MOV', 0
    STR_ADD     DB 'ADD', 0
    STR_SUB     DB 'SUB', 0
    STR_LOAD    DB 'LOAD', 0
    STR_STORE   DB 'STORE', 0
    STR_JMP     DB 'JMP', 0
    STR_JZ      DB 'JZ', 0
    STR_AND     DB 'AND', 0
    STR_OR      DB 'OR', 0
    STR_XOR     DB 'XOR', 0
    STR_HLT     DB 'HLT', 0

    STR_RUN     DB 'RUN', 0
    STR_DEMO    DB 'DEMO', 0
    STR_CLEAR   DB 'CLEAR', 0
    STR_LIST    DB 'LIST', 0

    ; --- Console Messages ---
    MSG_INTRO   DB '=== MiniVM-16 Interactive Assembler & Virtual Machine ===', 0Dh, 0Ah
                DB 'ISA: MOVI, MOV, ADD, SUB, AND, OR, XOR, LOAD, STORE, JMP, JZ, HLT', 0Dh, 0Ah
                DB 'Numbers: Decimal (10) or Hex (0Ah / 0x0A)', 0Dh, 0Ah
                DB 'Commands: DEMO (load sample) | LIST | CLEAR | RUN', 0Dh, 0Ah, 0Dh, 0Ah, '$'
    MSG_PROMPT  DB '> $'
    MSG_OK      DB '  [OK]', 0Dh, 0Ah, '$'
    MSG_DEMO_OK DB '  [DEMO LOADED] 38 bytes ready. Type LIST or RUN.', 0Dh, 0Ah, '$'
    MSG_CLR_OK  DB '  [CLEARED] Program buffer reset.', 0Dh, 0Ah, '$'
    MSG_SYNTAX  DB '  [SYNTAX ERROR] Invalid mnemonic, register, or number.', 0Dh, 0Ah, '$'
    MSG_FULL    DB '  [ERROR] Program buffer full (256 bytes).', 0Dh, 0Ah, '$'
    MSG_EMPTY   DB '  [ERROR] Program buffer is empty.', 0Dh, 0Ah, '$'

    MSG_BANNER  DB 0Dh, 0Ah, '=== MiniVM-16 Execution Started ===', 0Dh, 0Ah, '$'
    MSG_HALT    DB '[VM HALTED] Execution completed successfully.', 0Dh, 0Ah, '$'
    MSG_ERR_OP  DB '[VM ERROR] Invalid Opcode!', 0Dh, 0Ah, '$'
    MSG_ERR_REG DB '[VM ERROR] Invalid Register Index!', 0Dh, 0Ah, '$'
    MSG_ERR_MEM DB '[VM ERROR] Memory/Program Out of Bounds!', 0Dh, 0Ah, '$'

    MSG_DUMP    DB 0Dh, 0Ah, '--- Virtual CPU State Dump ---', 0Dh, 0Ah, '$'
    MSG_MEMHDR  DB '--- Virtual Memory (00h - 1Fh) ---', 0Dh, 0Ah, '$'
    LBL_R0      DB 'R0: 0x$'
    LBL_R1      DB '  R1: 0x$'
    LBL_R2      DB '  R2: 0x$'
    LBL_R3      DB '  R3: 0x$'
    LBL_IP      DB 0Dh, 0Ah, 'IP: 0x$'
    LBL_ZF      DB '  ZF: $'
    NEWLINE     DB 0Dh, 0Ah, '$'

.CODE
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX
    MOV ES, AX

    LEA DX, MSG_INTRO
    CALL PRINT_STR

; ============================================================================
; INTERACTIVE MINI-ASSEMBLER & MONITOR LOOP
; ============================================================================
ASM_LOOP:
    MOV AX, PROG_LEN
    CALL PRINT_HEX16
    LEA DX, MSG_PROMPT
    CALL PRINT_STR

    LEA DX, IN_BUF
    MOV AH, 0Ah
    INT 21h
    LEA DX, NEWLINE
    CALL PRINT_STR

    CALL PREPARE_INPUT
    LEA SI, IN_BUF + 2
    CALL SKIP_SPACES
    CMP BYTE PTR [SI], 0
    JE ASM_LOOP

    ; --- Monitor Commands ---
    LEA DI, STR_RUN
    CALL MATCH_WORD
    JNC CMD_RUN

    LEA DI, STR_DEMO
    CALL MATCH_WORD
    JNC CMD_DEMO

    LEA DI, STR_CLEAR
    CALL MATCH_WORD
    JNC CMD_CLEAR

    LEA DI, STR_LIST
    CALL MATCH_WORD
    JNC CMD_LIST

    JMP PARSE_INSN

CMD_RUN:
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR
    CMP PROG_LEN, 0
    JE ASM_EMPTY_ERR
    CALL RESET_VM_STATE
    JMP START_VM

CMD_DEMO:
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR
    CALL LOAD_DEMO_PROG
    LEA DX, MSG_DEMO_OK
    CALL PRINT_STR
    JMP ASM_LOOP

CMD_CLEAR:
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR
    MOV PROG_LEN, 0
    LEA DX, MSG_CLR_OK
    CALL PRINT_STR
    JMP ASM_LOOP

CMD_LIST:
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR
    CMP PROG_LEN, 0
    JE ASM_EMPTY_ERR
    CALL LIST_BYTECODE
    JMP ASM_LOOP

; --- Instruction Mnemonics ---
PARSE_INSN:
    LEA DI, STR_MOVI
    CALL MATCH_WORD
    JNC ASM_MOVI

    LEA DI, STR_MOV
    CALL MATCH_WORD
    JNC ASM_MOV

    LEA DI, STR_ADD
    CALL MATCH_WORD
    JNC ASM_ADD

    LEA DI, STR_SUB
    CALL MATCH_WORD
    JNC ASM_SUB

    LEA DI, STR_AND
    CALL MATCH_WORD
    JNC ASM_AND

    LEA DI, STR_OR
    CALL MATCH_WORD
    JNC ASM_OR

    LEA DI, STR_XOR
    CALL MATCH_WORD
    JNC ASM_XOR

    LEA DI, STR_LOAD
    CALL MATCH_WORD
    JNC ASM_LOAD

    LEA DI, STR_STORE
    CALL MATCH_WORD
    JNC ASM_STORE

    LEA DI, STR_JMP
    CALL MATCH_WORD
    JNC ASM_JMP

    LEA DI, STR_JZ
    CALL MATCH_WORD
    JNC ASM_JZ

    LEA DI, STR_HLT
    CALL MATCH_WORD
    JNC ASM_HLT

ASM_SYNTAX_ERR:
    LEA DX, MSG_SYNTAX
    CALL PRINT_STR
    JMP ASM_LOOP

ASM_EMPTY_ERR:
    LEA DX, MSG_EMPTY
    CALL PRINT_STR
    JMP ASM_LOOP

ASM_FULL_ERR:
    LEA DX, MSG_FULL
    CALL PRINT_STR
    JMP ASM_LOOP

; ----------------------------------------------------------------------------
; Assembler Handlers
; ----------------------------------------------------------------------------
ASM_MOVI:                       ; MOVI Rd, imm16 -> [01h] [dst] [lo] [hi]
    CALL PARSE_REG
    JC ASM_SYNTAX_ERR
    MOV BL, AL
    CALL SKIP_SEP
    JC ASM_SYNTAX_ERR
    CALL PARSE_NUM16
    JC ASM_SYNTAX_ERR
    MOV CX, AX
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR

    MOV AL, 01h
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, BL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, CL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, CH
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    JMP ASM_EMIT_OK

ASM_MOV:
    MOV BH, 02h
    JMP ASM_TWO_REG_COMMON

ASM_ADD:
    MOV BH, 03h
    JMP ASM_TWO_REG_COMMON

ASM_SUB:
    MOV BH, 04h
    JMP ASM_TWO_REG_COMMON

ASM_AND:
    MOV BH, 09h
    JMP ASM_TWO_REG_COMMON

ASM_OR:
    MOV BH, 0Ah
    JMP ASM_TWO_REG_COMMON

ASM_XOR:
    MOV BH, 0Bh

ASM_TWO_REG_COMMON:
    CALL PARSE_REG
    JC ASM_SYNTAX_ERR
    MOV BL, AL
    CALL SKIP_SEP
    JC ASM_SYNTAX_ERR
    CALL PARSE_REG
    JC ASM_SYNTAX_ERR
    MOV CL, AL
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR

    MOV AL, BH
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, BL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, CL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    JMP ASM_EMIT_OK

ASM_LOAD:                       ; LOAD Rd, addr8 -> [05h] [dst] [addr8]
    CALL PARSE_REG
    JC ASM_SYNTAX_ERR
    MOV BL, AL
    CALL SKIP_SEP
    JC ASM_SYNTAX_ERR
    CALL PARSE_NUM8
    JC ASM_SYNTAX_ERR
    MOV CL, AL
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR

    MOV AL, 05h
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, BL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, CL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    JMP ASM_EMIT_OK

ASM_STORE:                      ; STORE addr8, Rs -> [06h] [addr8] [src]
    CALL PARSE_NUM8
    JC ASM_SYNTAX_ERR
    MOV BL, AL
    CALL SKIP_SEP
    JC ASM_SYNTAX_ERR
    CALL PARSE_REG
    JC ASM_SYNTAX_ERR
    MOV CL, AL
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR

    MOV AL, 06h
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, BL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, CL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    JMP ASM_EMIT_OK

ASM_JMP:
    MOV BH, 07h
    JMP ASM_JUMP_COMMON

ASM_JZ:
    MOV BH, 08h

ASM_JUMP_COMMON:
    CALL PARSE_NUM16
    JC ASM_SYNTAX_ERR
    MOV CX, AX
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR

    MOV AL, BH
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, CL
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    MOV AL, CH
    CALL EMIT_BYTE
    JC ASM_FULL_ERR
    JMP ASM_EMIT_OK

ASM_HLT:
    CALL EXPECT_END
    JC ASM_SYNTAX_ERR
    MOV AL, 0FFh
    CALL EMIT_BYTE
    JC ASM_FULL_ERR

ASM_EMIT_OK:
    LEA DX, MSG_OK
    CALL PRINT_STR
    JMP ASM_LOOP

; ============================================================================
; FETCH - DECODE - EXECUTE CYCLE
; ============================================================================
START_VM:
    LEA DX, MSG_BANNER
    CALL PRINT_STR

VM_LOOP:
    CALL FETCH_BYTE
    JC ERR_BOUNDS

    CMP AL, 01h
    JE OP_MOVI
    CMP AL, 02h
    JE OP_MOV
    CMP AL, 03h
    JE OP_ADD
    CMP AL, 04h
    JE OP_SUB
    CMP AL, 05h
    JE OP_LOAD
    CMP AL, 06h
    JE OP_STORE
    CMP AL, 07h
    JE OP_JMP
    CMP AL, 08h
    JE OP_JZ
    CMP AL, 09h
    JE OP_AND
    CMP AL, 0Ah
    JE OP_OR
    CMP AL, 0Bh
    JE OP_XOR
    CMP AL, 0FFh
    JE OP_HLT

    JMP ERR_OPCODE

OP_MOVI:
    CALL FETCH_BYTE
    JC ERR_BOUNDS
    CALL VALIDATE_REG
    JC ERR_REG
    PUSH BX
    CALL FETCH_WORD
    JC ERR_BOUNDS
    POP BX
    MOV V_REGS[BX], AX
    JMP VM_LOOP

OP_MOV:
    CALL FETCH_TWO_REGS
    JC VM_EXIT
    MOV AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    JMP VM_LOOP

OP_ADD:
    CALL FETCH_TWO_REGS
    JC VM_EXIT
    MOV AX, V_REGS[BX]
    ADD AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    CALL UPDATE_ZF
    JMP VM_LOOP

OP_SUB:
    CALL FETCH_TWO_REGS
    JC VM_EXIT
    MOV AX, V_REGS[BX]
    SUB AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    CALL UPDATE_ZF
    JMP VM_LOOP

OP_AND:
    CALL FETCH_TWO_REGS
    JC VM_EXIT
    MOV AX, V_REGS[BX]
    AND AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    CALL UPDATE_ZF
    JMP VM_LOOP

OP_OR:
    CALL FETCH_TWO_REGS
    JC VM_EXIT
    MOV AX, V_REGS[BX]
    OR AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    CALL UPDATE_ZF
    JMP VM_LOOP

OP_XOR:
    CALL FETCH_TWO_REGS
    JC VM_EXIT
    MOV AX, V_REGS[BX]
    XOR AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    CALL UPDATE_ZF
    JMP VM_LOOP

OP_LOAD:
    CALL FETCH_BYTE
    JC ERR_BOUNDS
    CALL VALIDATE_REG
    JC ERR_REG
    PUSH BX
    CALL FETCH_BYTE
    JC ERR_BOUNDS
    CMP AL, 254
    JA ERR_BOUNDS
    XOR AH, AH
    MOV SI, AX
    MOV AX, WORD PTR V_MEM[SI]
    POP BX
    MOV V_REGS[BX], AX
    JMP VM_LOOP

OP_STORE:
    CALL FETCH_BYTE
    JC ERR_BOUNDS
    CMP AL, 254
    JA ERR_BOUNDS
    XOR AH, AH
    PUSH AX
    CALL FETCH_BYTE
    JC ERR_BOUNDS
    CALL VALIDATE_REG
    JC ERR_REG
    MOV AX, V_REGS[BX]
    POP SI
    MOV WORD PTR V_MEM[SI], AX
    JMP VM_LOOP

OP_JMP:
    CALL FETCH_WORD
    JC ERR_BOUNDS
    CMP AX, PROG_LEN
    JAE ERR_BOUNDS
    MOV V_IP, AX
    JMP VM_LOOP

OP_JZ:
    CALL FETCH_WORD
    JC ERR_BOUNDS
    CMP V_ZF, 1
    JNE VM_LOOP
    CMP AX, PROG_LEN
    JAE ERR_BOUNDS
    MOV V_IP, AX
    JMP VM_LOOP

OP_HLT:
    LEA DX, MSG_HALT
    CALL PRINT_STR
    JMP VM_EXIT

ERR_OPCODE:
    LEA DX, MSG_ERR_OP
    CALL PRINT_STR
    JMP VM_EXIT

ERR_REG:
    LEA DX, MSG_ERR_REG
    CALL PRINT_STR
    JMP VM_EXIT

ERR_BOUNDS:
    LEA DX, MSG_ERR_MEM
    CALL PRINT_STR

VM_EXIT:
    CALL DUMP_STATE
    MOV AH, 4Ch
    INT 21h
MAIN ENDP

; ============================================================================
; MONITOR & PARSER HELPERS
; ============================================================================

RESET_VM_STATE PROC
    MOV V_IP, 0
    MOV V_ZF, 0
    MOV V_REGS[0], 0
    MOV V_REGS[2], 0
    MOV V_REGS[4], 0
    MOV V_REGS[6], 0
    LEA DI, V_MEM
    MOV CX, 128
    XOR AX, AX
    REP STOSW
    RET
RESET_VM_STATE ENDP

LOAD_DEMO_PROG PROC
    LEA SI, DEMO_PROG
    LEA DI, V_PROG
    MOV CX, DEMO_LEN
    MOV PROG_LEN, CX
    REP MOVSB
    RET
LOAD_DEMO_PROG ENDP

LIST_BYTECODE PROC
    XOR SI, SI
LB_LOOP:
    CMP SI, PROG_LEN
    JAE LB_DONE
    MOV AX, SI
    AND AX, 0007h
    JNZ LB_BYTE
    CMP SI, 0
    JE LB_ADDR
    LEA DX, NEWLINE
    CALL PRINT_STR
LB_ADDR:
    MOV AX, SI
    CALL PRINT_HEX16
    MOV DL, ':'
    MOV AH, 02h
    INT 21h
    MOV DL, ' '
    INT 21h
LB_BYTE:
    MOV AL, V_PROG[SI]
    CALL PRINT_HEX8
    MOV DL, ' '
    MOV AH, 02h
    INT 21h
    INC SI
    JMP LB_LOOP
LB_DONE:
    LEA DX, NEWLINE
    CALL PRINT_STR
    RET
LIST_BYTECODE ENDP

PREPARE_INPUT PROC
    XOR CH, CH
    MOV CL, IN_BUF + 1
    LEA SI, IN_BUF + 2
    JCXZ PI_DONE
PI_LOOP:
    MOV AL, [SI]
    CMP AL, 'a'
    JB PI_NEXT
    CMP AL, 'z'
    JA PI_NEXT
    SUB AL, 20h
    MOV [SI], AL
PI_NEXT:
    INC SI
    LOOP PI_LOOP
PI_DONE:
    MOV BYTE PTR [SI], 0
    RET
PREPARE_INPUT ENDP

SKIP_SPACES PROC
SS_LOOP:
    CMP BYTE PTR [SI], ' '
    JNE SS_DONE
    INC SI
    JMP SS_LOOP
SS_DONE:
    RET
SKIP_SPACES ENDP

SKIP_SEP PROC
    CALL SKIP_SPACES
    CMP BYTE PTR [SI], ','
    JNE SSEP_NO_COMMA
    INC SI
    CALL SKIP_SPACES
SSEP_NO_COMMA:
    CMP BYTE PTR [SI], 0
    JE SSEP_ERR
    CLC
    RET
SSEP_ERR:
    STC
    RET
SKIP_SEP ENDP

EXPECT_END PROC
    CALL SKIP_SPACES
    CMP BYTE PTR [SI], 0
    JNE EE_ERR
    CLC
    RET
EE_ERR:
    STC
    RET
EXPECT_END ENDP

MATCH_WORD PROC
    PUSH SI
MW_LOOP:
    MOV AL, [DI]
    CMP AL, 0
    JE MW_CHECK_DELIM
    CMP AL, [SI]
    JNE MW_FAIL
    INC SI
    INC DI
    JMP MW_LOOP
MW_CHECK_DELIM:
    MOV AL, [SI]
    CMP AL, 0
    JE MW_OK
    CMP AL, ' '
    JE MW_OK
MW_FAIL:
    POP SI
    STC
    RET
MW_OK:
    ADD SP, 2
    CALL SKIP_SPACES
    CLC
    RET
MATCH_WORD ENDP

PARSE_REG PROC
    CMP BYTE PTR [SI], 'R'
    JNE PR_ERR
    MOV AL, [SI+1]
    CMP AL, '0'
    JB PR_ERR
    CMP AL, '3'
    JA PR_ERR
    SUB AL, '0'
    ADD SI, 2
    CLC
    RET
PR_ERR:
    STC
    RET
PARSE_REG ENDP

; Parses 16-bit number: supports decimal (10) or hex (0Ah / 0x0A). Returns AX.
PARSE_NUM16 PROC
    XOR AX, AX
    XOR CX, CX                  ; Digit counter

    ; Check for '0X' prefix
    CMP BYTE PTR [SI], '0'
    JNE PN_CHECK_H
    CMP BYTE PTR [SI+1], 'X'
    JNE PN_CHECK_H
    ADD SI, 2
    JMP PN_HEX_LOOP

PN_CHECK_H:
    ; Scan ahead to token end to check if trailing 'H' exists
    MOV DI, SI
PN_SCAN:
    MOV BL, [DI]
    CMP BL, 0
    JE PN_SCAN_END
    CMP BL, ' '
    JE PN_SCAN_END
    CMP BL, ','
    JE PN_SCAN_END
    INC DI
    JMP PN_SCAN

PN_SCAN_END:
    CMP DI, SI
    JE PN_ERR
    CMP BYTE PTR [DI-1], 'H'
    JE PN_HEX_SUFFIX

    ; --- Decimal Parse ---
PN_DEC_LOOP:
    MOV BL, [SI]
    CMP BL, 0
    JE PN_DEC_DONE
    CMP BL, ' '
    JE PN_DEC_DONE
    CMP BL, ','
    JE PN_DEC_DONE

    CMP BL, '0'
    JB PN_ERR
    CMP BL, '9'
    JA PN_ERR
    SUB BL, '0'
    INC CX

    MOV DX, 10
    MUL DX                      ; DX:AX = AX * 10
    JC PN_ERR                   ; Overflow > 65535
    XOR BH, BH
    ADD AX, BX
    JC PN_ERR
    INC SI
    JMP PN_DEC_LOOP

PN_DEC_DONE:
    CMP CX, 0
    JE PN_ERR
    CLC
    RET

    ; --- Hex Parse (0x... or ...h) ---
PN_HEX_SUFFIX:
    ; Parse until 'H'
PN_HEX_LOOP:
    MOV BL, [SI]
    CMP BL, 0
    JE PN_HEX_DONE
    CMP BL, ' '
    JE PN_HEX_DONE
    CMP BL, ','
    JE PN_HEX_DONE
    CMP BL, 'H'
    JE PN_CONSUME_H

    INC CX
    CMP CX, 4
    JA PN_ERR                   ; More than 4 hex digits

    SHL AX, 4
    CMP BL, '0'
    JB PN_ERR
    CMP BL, '9'
    JBE PN_HEX_DIGIT
    CMP BL, 'A'
    JB PN_ERR
    CMP BL, 'F'
    JBE PN_HEX_ALPHA
    JMP PN_ERR

PN_HEX_DIGIT:
    SUB BL, '0'
    OR AL, BL
    INC SI
    JMP PN_HEX_LOOP

PN_HEX_ALPHA:
    SUB BL, 'A' - 10
    OR AL, BL
    INC SI
    JMP PN_HEX_LOOP

PN_CONSUME_H:
    INC SI
PN_HEX_DONE:
    CMP CX, 0
    JE PN_ERR
    CLC
    RET

PN_ERR:
    STC
    RET
PARSE_NUM16 ENDP

; Parses 8-bit number (0..255) into AL
PARSE_NUM8 PROC
    CALL PARSE_NUM16
    JC PN8_ERR
    CMP AH, 0
    JNE PN8_ERR
    CLC
    RET
PN8_ERR:
    STC
    RET
PARSE_NUM8 ENDP

EMIT_BYTE PROC
    MOV DI, PROG_LEN
    CMP DI, 256
    JAE EB_FULL
    MOV V_PROG[DI], AL
    INC PROG_LEN
    CLC
    RET
EB_FULL:
    STC
    RET
EMIT_BYTE ENDP

; ============================================================================
; VM EXECUTION & OUTPUT HELPERS
; ============================================================================

FETCH_BYTE PROC
    MOV SI, V_IP
    CMP SI, PROG_LEN
    JAE FB_OOB
    MOV AL, V_PROG[SI]
    INC V_IP
    CLC
    RET
FB_OOB:
    STC
    RET
FETCH_BYTE ENDP

FETCH_WORD PROC
    CALL FETCH_BYTE
    JC FW_OOB
    MOV BL, AL
    CALL FETCH_BYTE
    JC FW_OOB
    MOV AH, AL
    MOV AL, BL
    CLC
    RET
FW_OOB:
    STC
    RET
FETCH_WORD ENDP

VALIDATE_REG PROC
    CMP AL, 3
    JA VR_INVALID
    XOR AH, AH
    SHL AX, 1
    MOV BX, AX
    CLC
    RET
VR_INVALID:
    STC
    RET
VALIDATE_REG ENDP

FETCH_TWO_REGS PROC
    CALL FETCH_BYTE
    JC FTR_BOUNDS
    CALL VALIDATE_REG
    JC FTR_REG
    PUSH BX
    CALL FETCH_BYTE
    JC FTR_BOUNDS_POP
    CALL VALIDATE_REG
    JC FTR_REG_POP
    MOV DI, BX
    POP BX
    CLC
    RET
FTR_BOUNDS_POP:
    POP BX
FTR_BOUNDS:
    LEA DX, MSG_ERR_MEM
    CALL PRINT_STR
    STC
    RET
FTR_REG_POP:
    POP BX
FTR_REG:
    LEA DX, MSG_ERR_REG
    CALL PRINT_STR
    STC
    RET
FETCH_TWO_REGS ENDP

UPDATE_ZF PROC
    CMP AX, 0
    JE UZ_SET
    MOV V_ZF, 0
    RET
UZ_SET:
    MOV V_ZF, 1
    RET
UPDATE_ZF ENDP

DUMP_STATE PROC
    LEA DX, MSG_DUMP
    CALL PRINT_STR

    LEA DX, LBL_R0
    CALL PRINT_STR
    MOV AX, V_REGS[0]
    CALL PRINT_HEX16

    LEA DX, LBL_R1
    CALL PRINT_STR
    MOV AX, V_REGS[2]
    CALL PRINT_HEX16

    LEA DX, LBL_R2
    CALL PRINT_STR
    MOV AX, V_REGS[4]
    CALL PRINT_HEX16

    LEA DX, LBL_R3
    CALL PRINT_STR
    MOV AX, V_REGS[6]
    CALL PRINT_HEX16

    LEA DX, LBL_IP
    CALL PRINT_STR
    MOV AX, V_IP
    CALL PRINT_HEX16

    LEA DX, LBL_ZF
    CALL PRINT_STR
    MOV DL, V_ZF
    ADD DL, '0'
    MOV AH, 02h
    INT 21h

    LEA DX, NEWLINE
    CALL PRINT_STR
    LEA DX, MSG_MEMHDR
    CALL PRINT_STR

    ; Dump V_MEM[00h..1Fh] as two 16-byte rows
    XOR SI, SI
DM_ROW:
    CMP SI, 20h
    JAE DM_DONE
    MOV AX, SI
    CALL PRINT_HEX8
    MOV DL, ':'
    MOV AH, 02h
    INT 21h
    MOV DL, ' '
    INT 21h

    MOV CX, 16
DM_COL:
    MOV AL, V_MEM[SI]
    CALL PRINT_HEX8
    MOV DL, ' '
    MOV AH, 02h
    INT 21h
    INC SI
    LOOP DM_COL

    LEA DX, NEWLINE
    CALL PRINT_STR
    JMP DM_ROW

DM_DONE:
    RET
DUMP_STATE ENDP

PRINT_HEX8 PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV BL, AL
    MOV CX, 2
PH8_LOOP:
    ROL BL, 4
    MOV DL, BL
    AND DL, 0Fh
    CMP DL, 9
    JBE PH8_DIGIT
    ADD DL, 7
PH8_DIGIT:
    ADD DL, '0'
    MOV AH, 02h
    INT 21h
    LOOP PH8_LOOP
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_HEX8 ENDP

PRINT_HEX16 PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV CX, 4
    MOV BX, AX
PH_LOOP:
    ROL BX, 4
    MOV DL, BL
    AND DL, 0Fh
    CMP DL, 9
    JBE PH_DIGIT
    ADD DL, 7
PH_DIGIT:
    ADD DL, '0'
    MOV AH, 02h
    INT 21h
    LOOP PH_LOOP
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_HEX16 ENDP

PRINT_STR PROC
    MOV AH, 09h
    INT 21h
    RET
PRINT_STR ENDP

END MAIN