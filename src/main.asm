; MiniVM-16 (MVP) - 16-bit Custom Virtual Machine in 8086 Assembly
.MODEL SMALL
.STACK 100h

.DATA
    ; --- Virtual CPU State ---
    V_REGS      DW 4 DUP(0)         ; R0, R1, R2, R3 (16-bit each)
    V_IP        DW 0                ; Virtual Instruction Pointer
    V_ZF        DB 0                ; Virtual Zero Flag (0 or 1)
    V_MEM       DB 256 DUP(0)       ; 256-byte Virtual Data Memory

    ; --- Embedded Demo Bytecode Program (38 bytes) ---
    ; Computes: R0 = 10 + 20 (30), stores 30 at MEM[10h], loops 3 times adding 20
    ; to R0 (final R0 = 90 = 005Ah), reloads MEM[10h] into R1 (30 = 001Eh), halts.
    V_PROG      DB 01h, 00h, 0Ah, 00h   ; 00h: MOVI R0, 10
                DB 01h, 01h, 14h, 00h   ; 04h: MOVI R1, 20
                DB 03h, 00h, 01h        ; 08h: ADD  R0, R1      (R0 = 30)
                DB 06h, 10h, 00h        ; 0Bh: STORE 10h, R0    (MEM[10h] = 30)
                DB 01h, 02h, 03h, 00h   ; 0Eh: MOVI R2, 3       (Loop counter = 3)
                DB 01h, 03h, 01h, 00h   ; 12h: MOVI R3, 1       (Decrement step = 1)
                ; --- Loop Start (16h) ---
                DB 08h, 22h, 00h        ; 16h: JZ   22h         (Exit if ZF == 1)
                DB 03h, 00h, 01h        ; 19h: ADD  R0, R1      (R0 += 20)
                DB 04h, 02h, 03h        ; 1Ch: SUB  R2, R3      (R2 -= 1, sets ZF)
                DB 07h, 16h, 00h        ; 1Fh: JMP  16h         (Repeat loop)
                ; --- Loop End (22h) ---
                DB 05h, 01h, 10h        ; 22h: LOAD R1, 10h     (R1 = MEM[10h] = 30)
                DB 0FFh                 ; 25h: HLT
    PROG_LEN    EQU $ - V_PROG

    ; --- Console Messages ---
    MSG_BANNER  DB '=== MiniVM-16 Execution Started ===', 0Dh, 0Ah, '$'
    MSG_HALT    DB 0Dh, 0Ah, '[VM HALTED] Execution completed successfully.', 0Dh, 0Ah, '$'
    MSG_ERR_OP  DB 0Dh, 0Ah, '[VM ERROR] Invalid Opcode!', 0Dh, 0Ah, '$'
    MSG_ERR_REG DB 0Dh, 0Ah, '[VM ERROR] Invalid Register Index!', 0Dh, 0Ah, '$'
    MSG_ERR_MEM DB 0Dh, 0Ah, '[VM ERROR] Memory/Program Out of Bounds!', 0Dh, 0Ah, '$'

    MSG_DUMP    DB 0Dh, 0Ah, '--- Virtual CPU State Dump ---', 0Dh, 0Ah, '$'
    LBL_R0      DB 'R0: 0x$'
    LBL_R1      DB '  R1: 0x$'
    LBL_R2      DB '  R2: 0x$'
    LBL_R3      DB '  R3: 0x$'
    LBL_IP      DB 0Dh, 0Ah, 'IP: 0x$'
    LBL_ZF      DB '  ZF: $'
    LBL_MEM10   DB '  MEM[10h]: 0x$'
    NEWLINE     DB 0Dh, 0Ah, '$'

.CODE
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX

    LEA DX, MSG_BANNER
    CALL PRINT_STR

; ============================================================================
; FETCH - DECODE - EXECUTE CYCLE
; ============================================================================
VM_LOOP:
    CALL FETCH_BYTE             ; Returns next byte in AL; CF=1 if out of bounds
    JC ERR_BOUNDS

    ; --- Decode Opcode ---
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
    CMP AL, 0FFh
    JE OP_HLT

    JMP ERR_OPCODE              ; Unknown opcode

; ----------------------------------------------------------------------------
; Instruction Handlers
; ----------------------------------------------------------------------------
OP_MOVI:                        ; [01h] [dst] [imm_lo] [imm_hi]
    CALL FETCH_BYTE
    JC ERR_BOUNDS
    CALL VALIDATE_REG           ; Converts reg index in AL -> byte offset in BX
    JC ERR_REG
    PUSH BX                     ; Save destination offset

    CALL FETCH_WORD             ; Returns 16-bit immediate in AX
    JC ERR_BOUNDS
    POP BX
    MOV V_REGS[BX], AX
    JMP VM_LOOP

OP_MOV:                         ; [02h] [dst] [src]
    CALL FETCH_TWO_REGS         ; Returns dst offset in BX, src offset in DI
    JC VM_FAULT_HANDLED
    MOV AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    JMP VM_LOOP

OP_ADD:                         ; [03h] [dst] [src]
    CALL FETCH_TWO_REGS
    JC VM_FAULT_HANDLED
    MOV AX, V_REGS[BX]
    ADD AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    CALL UPDATE_ZF
    JMP VM_LOOP

OP_SUB:                         ; [04h] [dst] [src]
    CALL FETCH_TWO_REGS
    JC VM_FAULT_HANDLED
    MOV AX, V_REGS[BX]
    SUB AX, V_REGS[DI]
    MOV V_REGS[BX], AX
    CALL UPDATE_ZF
    JMP VM_LOOP

OP_LOAD:                        ; [05h] [dst] [addr8]
    CALL FETCH_BYTE
    JC ERR_BOUNDS
    CALL VALIDATE_REG           ; BX = dst offset
    JC ERR_REG
    PUSH BX

    CALL FETCH_BYTE             ; AL = addr8
    JC ERR_BOUNDS
    CMP AL, 254                 ; Ensure 2-byte word fits within 0..255
    JA ERR_BOUNDS

    XOR AH, AH
    MOV SI, AX
    MOV AX, WORD PTR V_MEM[SI]  ; Read 16-bit word from virtual memory
    POP BX
    MOV V_REGS[BX], AX
    JMP VM_LOOP

OP_STORE:                       ; [06h] [addr8] [src]
    CALL FETCH_BYTE             ; AL = addr8
    JC ERR_BOUNDS
    CMP AL, 254
    JA ERR_BOUNDS
    XOR AH, AH
    PUSH AX                     ; Save memory address

    CALL FETCH_BYTE             ; AL = src reg
    JC ERR_BOUNDS
    CALL VALIDATE_REG           ; BX = src offset
    JC ERR_REG

    MOV AX, V_REGS[BX]
    POP SI                      ; SI = memory address
    MOV WORD PTR V_MEM[SI], AX  ; Write 16-bit word to virtual memory
    JMP VM_LOOP

OP_JMP:                         ; [07h] [target_lo] [target_hi]
    CALL FETCH_WORD             ; AX = target16
    JC ERR_BOUNDS
    CMP AX, PROG_LEN
    JAE ERR_BOUNDS
    MOV V_IP, AX
    JMP VM_LOOP

OP_JZ:                          ; [08h] [target_lo] [target_hi]
    CALL FETCH_WORD             ; AX = target16
    JC ERR_BOUNDS
    CMP V_ZF, 1
    JNE VM_LOOP                 ; Not zero -> continue sequentially
    CMP AX, PROG_LEN
    JAE ERR_BOUNDS
    MOV V_IP, AX
    JMP VM_LOOP

OP_HLT:                         ; [FFh]
    LEA DX, MSG_HALT
    CALL PRINT_STR
    JMP VM_EXIT

; ----------------------------------------------------------------------------
; Error Handlers
; ----------------------------------------------------------------------------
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
    JMP VM_EXIT

VM_FAULT_HANDLED:
    JMP VM_EXIT

VM_EXIT:
    CALL DUMP_STATE
    MOV AH, 4Ch
    INT 21h
MAIN ENDP

; ============================================================================
; HELPER SUBROUTINES
; ============================================================================

; Fetches 1 byte at V_IP into AL and increments V_IP. Sets CF=1 on out-of-bounds.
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

; Fetches 2 bytes (little-endian) at V_IP into AX. Sets CF=1 on out-of-bounds.
FETCH_WORD PROC
    CALL FETCH_BYTE
    JC FW_OOB
    MOV BL, AL                  ; Low byte
    CALL FETCH_BYTE
    JC FW_OOB
    MOV AH, AL                  ; High byte
    MOV AL, BL
    CLC
    RET
FW_OOB:
    STC
    RET
FETCH_WORD ENDP

; Validates register ID in AL (0..3). Returns byte offset (0,2,4,6) in BX.
VALIDATE_REG PROC
    CMP AL, 3
    JA VR_INVALID
    XOR AH, AH
    SHL AX, 1                   ; Multiply index by 2 for 16-bit word table
    MOV BX, AX
    CLC
    RET
VR_INVALID:
    STC
    RET
VALIDATE_REG ENDP

; Fetches dst and src register bytes, validates both. Returns BX=dst, DI=src.
FETCH_TWO_REGS PROC
    CALL FETCH_BYTE
    JC FTR_BOUNDS
    CALL VALIDATE_REG
    JC FTR_REG
    PUSH BX                     ; Save dst offset

    CALL FETCH_BYTE
    JC FTR_BOUNDS_POP
    CALL VALIDATE_REG
    JC FTR_REG_POP
    MOV DI, BX                  ; DI = src offset
    POP BX                      ; BX = dst offset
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

; Updates V_ZF based on whether AX == 0
UPDATE_ZF PROC
    CMP AX, 0
    JE UZ_SET
    MOV V_ZF, 0
    RET
UZ_SET:
    MOV V_ZF, 1
    RET
UPDATE_ZF ENDP

; ============================================================================
; OUTPUT & FORMATTING ROUTINES
; ============================================================================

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

    LEA DX, LBL_MEM10
    CALL PRINT_STR
    MOV AX, WORD PTR V_MEM[10h]
    CALL PRINT_HEX16

    LEA DX, NEWLINE
    CALL PRINT_STR
    RET
DUMP_STATE ENDP

; Prints 16-bit value in AX as 4 uppercase hex digits
PRINT_HEX16 PROC
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV CX, 4
    MOV BX, AX
PH_LOOP:
    ROL BX, 4                   ; Bring highest nibble to lowest 4 bits
    MOV DL, BL
    AND DL, 0Fh
    CMP DL, 9
    JBE PH_DIGIT
    ADD DL, 7                   ; 'A' - '0' - 10 = 7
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