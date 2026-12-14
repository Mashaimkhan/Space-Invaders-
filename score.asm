; ============================================================================
;  score.asm  --  high-score table with Win32 file I/O (scores.dat)
;  SPACE INVADERS - COAL Lab Semester Project (CEL324), Fall 2026
;  GitHub : <PASTE YOUR REPOSITORY LINK HERE>
;
;  Beginner notes: this file stores five names and five scores.
;  It uses simple loops to copy bytes and DWORD values. Windows file
;  functions are required to save the table between game sessions.
;
;  File layout (100 bytes):  5 names x 16 bytes, then 5 scores x 4 bytes.
; ============================================================================
.686
.model flat, stdcall
OPTION CASEMAP:NONE
INCLUDE invaders.inc
INCLUDELIB kernel32.lib

CreateFileA   PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
ReadFile      PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
WriteFile     PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
CloseHandle   PROTO :DWORD

GENERIC_READ          EQU 80000000h
GENERIC_WRITE         EQU 40000000h
OPEN_EXISTING         EQU 3
CREATE_ALWAYS         EQU 2
FILE_ATTRIBUTE_NORMAL EQU 80h
INVALID_HANDLE        EQU -1

.data
g_hsNames   BYTE 80 DUP(0)             ; 5 entries x 16 bytes (text, 0-terminated)
g_hsScores  DWORD 5 DUP(0)             ; best score first
hsFile      BYTE "scores.dat", 0
hsBytes     DWORD 0

; factory defaults used when no file exists yet
defNames    BYTE "NOVA", 12 DUP(0)
            BYTE "LYRA", 12 DUP(0)
            BYTE "ORION", 11 DUP(0)
            BYTE "VEGA", 12 DUP(0)
            BYTE "SIRIUS", 10 DUP(0)
defScores   DWORD 3000, 2000, 1200, 800, 400

.code
Score_Defaults PROC USES eax ecx esi edi
    ; Copy the 80 name bytes one at a time.
    mov esi, OFFSET defNames
    mov edi, OFFSET g_hsNames
    mov ecx, 80
SD_NameLoop:
    mov al, [esi]
    mov [edi], al
    inc esi
    inc edi
    loop SD_NameLoop

    ; Copy the five DWORD scores one at a time.
    mov esi, OFFSET defScores
    mov edi, OFFSET g_hsScores
    mov ecx, 5
SD_ScoreLoop:
    mov eax, [esi]
    mov [edi], eax
    add esi, 4
    add edi, 4
    loop SD_ScoreLoop
    ret
Score_Defaults ENDP

; Score_Load: fill the table from scores.dat (or defaults)
Score_Load PROC USES ebx ecx eax
    call Score_Defaults
    invoke CreateFileA, ADDR hsFile, GENERIC_READ, 0, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0
    cmp eax, INVALID_HANDLE
    je SL_Done
    mov ebx, eax
    invoke ReadFile, ebx, ADDR g_hsNames, 80, ADDR hsBytes, 0
    invoke ReadFile, ebx, ADDR g_hsScores, 20, ADDR hsBytes, 0
    cmp hsBytes, 20
    je SL_Close
    call Score_Defaults                ; short or damaged file
SL_Close:
    invoke CloseHandle, ebx
    xor ecx, ecx                       ; make sure every name is terminated
SL_Term:
    ; Each name uses 16 bytes. Find the last byte of this name.
    mov eax, ecx
    add eax, eax
    add eax, eax
    add eax, eax
    add eax, eax                 ; EAX = ECX * 16
    add eax, 15
    mov g_hsNames[eax], 0
    inc ecx
    cmp ecx, 5
    jb SL_Term
SL_Done:
    ret
Score_Load ENDP

; Score_Save: write the table to scores.dat
Score_Save PROC USES ebx eax
    invoke CreateFileA, ADDR hsFile, GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0
    cmp eax, INVALID_HANDLE
    je SS_Done
    mov ebx, eax
    invoke WriteFile, ebx, ADDR g_hsNames, 80, ADDR hsBytes, 0
    invoke WriteFile, ebx, ADDR g_hsScores, 20, ADDR hsBytes, 0
    invoke CloseHandle, ebx
SS_Done:
    ret
Score_Save ENDP

; Score_Qualifies(score) -> EAX = 1 if the score belongs in the top 5
Score_Qualifies PROC USES edx, sc:DWORD
    xor eax, eax
    mov edx, sc
    test edx, edx
    jz SQ_Done
    cmp edx, g_hsScores[16]            ; 5th (lowest) entry
    jbe SQ_Done
    mov eax, 1
SQ_Done:
    ret
Score_Qualifies ENDP

; Score_Insert(pName, score): put the new result in the correct place.
; Higher scores stay near the top; the old fifth place is removed.
Score_Insert PROC USES eax ebx ecx edx esi edi, pName:DWORD, sc:DWORD
    ; Step 1: find where the new score belongs.
    mov ebx, 0                          ; EBX = position (0 to 4)
    mov esi, OFFSET g_hsScores

SI_Find:
    cmp ebx, 5
    jae SI_Done
    mov eax, sc
    cmp eax, [esi]
    ja SI_Found
    add esi, 4                          ; move to the next score
    inc ebx
    jmp SI_Find

SI_Found:
    ; Step 2: move lower scores and names down by one place.
    ; Start at the last slot and move backwards until the new position.
    mov ecx, 4
SI_Shift:
    cmp ecx, ebx
    jbe SI_Place

    ; Copy the score from the slot above.
    mov eax, ecx
    dec eax
    add eax, eax
    add eax, eax                         ; previous score index * 4
    mov esi, OFFSET g_hsScores
    add esi, eax
    mov eax, [esi]
    mov esi, OFFSET g_hsScores
    mov edx, ecx
    add edx, edx
    add edx, edx                         ; current score index * 4
    add esi, edx
    mov [esi], eax

    ; Copy the 16-byte name from the slot above.
    mov eax, ecx
    dec eax
    mov esi, eax
    ; Each name has 16 bytes, so multiply its position by 16.
    add esi, esi
    add esi, esi
    add esi, esi
    add esi, esi
    add esi, OFFSET g_hsNames

    mov edi, ecx
    add edi, edi
    add edi, edi
    add edi, edi
    add edi, edi
    add edi, OFFSET g_hsNames

    push ecx
    mov ecx, 16
SI_CopyName:
    mov al, [esi]
    mov [edi], al
    inc esi
    inc edi
    loop SI_CopyName
    pop ecx

    dec ecx
    jmp SI_Shift

SI_Place:
    ; Step 3: save the new score in its position.
    mov eax, ebx
    add eax, eax
    add eax, eax
    mov edi, OFFSET g_hsScores
    add edi, eax
    mov eax, sc
    mov [edi], eax

    ; Step 4: clear the selected 16-byte name space.
    mov eax, ebx
    add eax, eax
    add eax, eax
    add eax, eax
    add eax, eax
    mov edi, OFFSET g_hsNames
    add edi, eax
    mov ecx, 16
    mov al, 0
SI_ClearName:
    mov [edi], al
    inc edi
    loop SI_ClearName

    ; Step 5: copy up to 15 letters from the player's name.
    mov esi, pName
    mov eax, ebx
    add eax, eax
    add eax, eax
    add eax, eax
    add eax, eax
    mov edi, OFFSET g_hsNames
    add edi, eax
    mov ecx, 15
SI_CopyPlayerName:
    mov al, [esi]
    cmp al, 0
    je SI_Done
    mov [edi], al
    inc esi
    inc edi
    loop SI_CopyPlayerName

SI_Done:
    ret
Score_Insert ENDP

END
