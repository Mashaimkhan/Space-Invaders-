; ============================================================================
;  gfx.asm  --  Win32 window, double-buffered GDI renderer, keyboard, main loop
;  SPACE INVADERS - COAL Lab Semester Project (CEL324), Fall 2026
;  GitHub : <PASTE YOUR REPOSITORY LINK HERE>
;
;  Concepts used here: Win32 API through PROTO/INVOKE (CreateWindowEx,
;  PeekMessage, BitBlt, PatBlt, GetAsyncKeyState, GetTickCount, Sleep),
;  window procedure with stack-frame parameters, sprites stored as simple 0/1 BYTE arrays, loops, comparisons, and drawing
;  calls to the Windows graphics functions. This file does not use Irvine32.
; ============================================================================
.686
.model flat, stdcall
OPTION CASEMAP:NONE
INCLUDE invaders.inc
INCLUDELIB user32.lib
INCLUDELIB gdi32.lib
INCLUDELIB kernel32.lib

; ------------------------------------------------------- Win32 prototypes --
GetModuleHandleA        PROTO :DWORD
LoadCursorA             PROTO :DWORD,:DWORD
RegisterClassExA        PROTO :DWORD
CreateWindowExA         PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
AdjustWindowRect        PROTO :DWORD,:DWORD,:DWORD
GetSystemMetrics        PROTO :DWORD
ShowWindow              PROTO :DWORD,:DWORD
UpdateWindow            PROTO :DWORD
SetForegroundWindow     PROTO :DWORD
GetForegroundWindow     PROTO
PeekMessageA            PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
TranslateMessage        PROTO :DWORD
DispatchMessageA        PROTO :DWORD
DefWindowProcA          PROTO :DWORD,:DWORD,:DWORD,:DWORD
PostQuitMessage         PROTO :DWORD
DestroyWindow           PROTO :DWORD
GetDC                   PROTO :DWORD
ReleaseDC               PROTO :DWORD,:DWORD
CreateCompatibleDC      PROTO :DWORD
CreateCompatibleBitmap  PROTO :DWORD,:DWORD,:DWORD
SelectObject            PROTO :DWORD,:DWORD
DeleteObject            PROTO :DWORD
DeleteDC                PROTO :DWORD
BitBlt                  PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
PatBlt                  PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
CreateSolidBrush        PROTO :DWORD
CreateFontA             PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
SetBkMode               PROTO :DWORD,:DWORD
SetTextColor            PROTO :DWORD,:DWORD
SetTextAlign            PROTO :DWORD,:DWORD
TextOutA                PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
GetAsyncKeyState        PROTO :DWORD
GetTickCount            PROTO
Sleep                   PROTO :DWORD
lstrlenA                PROTO :DWORD

; --------------------------------------------- prototypes of local procs ----
FmtNum        PROTO :DWORD,:DWORD,:DWORD
DrawStr       PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD,:DWORD
DrawSprite    PROTO :DWORD,:DWORD,:DWORD,:DWORD,:DWORD
WndProc       PROTO :DWORD,:DWORD,:DWORD,:DWORD

; ------------------------------------------------------------ constants ----
WM_DESTROY    EQU 2
WM_ERASEBKGND EQU 14h
WM_QUIT       EQU 12h
PM_REMOVE     EQU 1
IDC_ARROW     EQU 32512
SRCCOPY       EQU 00CC0020h
PATCOPY       EQU 00F00021h
WND_STYLE     EQU 00CA0000h      ; WS_OVERLAPPED|WS_CAPTION|WS_SYSMENU|WS_MINIMIZEBOX
TA_LEFT       EQU 0
TA_RIGHT      EQU 2
TA_CENTER     EQU 6
BG_BANDS      EQU 33
BG_BAND_H     EQU 20

VK_LEFT       EQU 25h
VK_UP         EQU 26h
VK_RIGHT      EQU 27h
VK_SPACE      EQU 20h
VK_RETURN     EQU 0Dh
VK_ESCAPE     EQU 1Bh

; ------------------------------------------------------------- colours -------
COL_WHITE     EQU 0FFFFFFh
COL_GRAY      EQU 0C8AAA0h
COL_YELLOW    EQU 046E1FFh
COL_CYAN      EQU 0FFE63Ch
COL_RED       EQU 04646FFh
COL_GREEN     EQU 082FF46h

; ---------------------------------------------------------- structures -----
MY_WNDCLASSEX STRUCT
    cbSize        DWORD ?
    style         DWORD ?
    lpfnWndProc   DWORD ?
    cbClsExtra    DWORD ?
    cbWndExtra    DWORD ?
    hInstance     DWORD ?
    hIcon         DWORD ?
    hCursor       DWORD ?
    hbrBackground DWORD ?
    lpszMenuName  DWORD ?
    lpszClassName DWORD ?
    hIconSm       DWORD ?
MY_WNDCLASSEX ENDS

MY_MSG STRUCT
    hwnd     DWORD ?
    msgId    DWORD ?
    wParam   DWORD ?
    lParam   DWORD ?
    msgTime  DWORD ?
    ptx      DWORD ?
    pty      DWORD ?
MY_MSG ENDS

MY_RECT STRUCT
    left     DWORD ?
    top      DWORD ?
    right    DWORD ?
    bottom   DWORD ?
MY_RECT ENDS

.data
g_wc          MY_WNDCLASSEX <>
g_msg         MY_MSG <>
g_registered  DWORD 0
g_hInst       DWORD 0
g_hwnd        DWORD 0
g_hdcMem      DWORD 0              ; back buffer
g_hbmMem      DWORD 0
g_hdcBg       DWORD 0              ; pre-rendered background
g_hbmBg       DWORD 0
g_fontBig     DWORD 0
g_fontSmall   DWORD 0
g_lastTick    DWORD 0
g_prevKeys    DWORD 0
g_brushes     DWORD BR_COUNT DUP(0)

szClass       BYTE "SpaceInvadersCOAL", 0
szTitle       BYTE "SPACE INVADERS  -  COAL Lab Project  |  Bahria University Islamabad", 0
szFont        BYTE "Consolas", 0

; text buffers (digits are patched in with FmtNum)
bufScore      BYTE "SCORE 000000", 0
bufHi         BYTE "HI-SCORE 000000", 0
bufWaveHud    BYTE "WAVE 01", 0
bufWaveBig    BYTE "WAVE 01", 0
bufFinal      BYTE "FINAL SCORE 000000", 0
bufPop        BYTE "+000", 0
bufDbg        BYTE "F 000000", 0
sLives        BYTE "LIVES", 0
sReady        BYTE "GET READY", 0
sPaused       BYTE "PAUSED", 0
sResume       BYTE "PRESS P TO RESUME", 0
sOver         BYTE "GAME OVER", 0
sEnter        BYTE "PRESS ENTER", 0

; brush colours, order must match BR_xxx constants in invaders.inc
g_brushColors DWORD 0694B46h     ; BR_DGRAY
              DWORD 0B9968Ch   ; BR_GRAY
              DWORD 0FFFFFFh   ; BR_WHITE
              DWORD 082FF46h    ; BR_GREEN
              DWORD 0FFE63Ch    ; BR_CYAN
              DWORD 0C846FFh    ; BR_MAGENTA
              DWORD 03C3CFFh     ; BR_RED
              DWORD 046E1FFh    ; BR_YELLOW
              DWORD 02896FFh    ; BR_ORANGE
              DWORD 08C3C28h     ; BR_BLUE

; ------------------------------------------------------------- sprites -----
; Every row is a list of pixels. 1 = draw a pixel, 0 = leave it empty.
spr_squidA BYTE 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0
            BYTE 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0
            BYTE 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0
            BYTE 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 0
            BYTE 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0
            BYTE 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0
            BYTE 0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 0
            BYTE 0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 0
spr_squidB BYTE 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0
            BYTE 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0
            BYTE 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0
            BYTE 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 0
            BYTE 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0
            BYTE 0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 0
            BYTE 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0
            BYTE 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0
spr_crabA BYTE 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0
            BYTE 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0
            BYTE 0, 0, 1, 1, 1, 1, 1, 1, 1, 0, 0
            BYTE 0, 1, 1, 0, 1, 1, 1, 0, 1, 1, 0
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 1, 0, 1, 1, 1, 1, 1, 1, 1, 0, 1
            BYTE 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 1
            BYTE 0, 0, 0, 1, 1, 0, 1, 1, 0, 0, 0
spr_crabB BYTE 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0
            BYTE 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1
            BYTE 1, 0, 1, 1, 1, 1, 1, 1, 1, 0, 1
            BYTE 1, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0
            BYTE 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0
            BYTE 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0
spr_octA BYTE 0, 0, 0, 1, 1, 1, 1, 1, 0, 0, 0
            BYTE 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 1, 1, 1, 0, 0, 1, 0, 0, 1, 1, 1
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 0, 0, 0, 1, 1, 0, 1, 1, 0, 0, 0
            BYTE 0, 0, 1, 1, 0, 0, 0, 1, 1, 0, 0
            BYTE 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1
spr_octB BYTE 0, 0, 0, 1, 1, 1, 1, 1, 0, 0, 0
            BYTE 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 1, 1, 1, 0, 0, 1, 0, 0, 1, 1, 1
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 0, 0, 1, 1, 1, 0, 1, 1, 1, 0, 0
            BYTE 0, 1, 1, 0, 0, 0, 0, 0, 1, 1, 0
            BYTE 0, 0, 1, 1, 0, 0, 0, 1, 1, 0, 0
spr_player BYTE 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0
            BYTE 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0
            BYTE 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0
            BYTE 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
spr_ufo BYTE 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0
            BYTE 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0
            BYTE 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0
            BYTE 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0, 1, 1, 0
            BYTE 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
            BYTE 0, 0, 1, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1, 1, 0, 0
            BYTE 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0

; sprite table: index = alien kind*2 + animation frame
g_sprTbl    DWORD OFFSET spr_squidA, OFFSET spr_squidB
            DWORD OFFSET spr_crabA,  OFFSET spr_crabB
            DWORD OFFSET spr_octA,   OFFSET spr_octB

.code
; ============================================================================
;  FmtNum(value, pDest, nDigits)  -  write value as zero-padded decimal text
; ============================================================================
FmtNum PROC USES eax ebx ecx edx edi, value:DWORD, pDest:DWORD, nDigits:DWORD
    mov edi, pDest
    mov ecx, nDigits
    add edi, ecx
    mov BYTE PTR [edi], 0
    mov eax, value
    mov ebx, 10
FN_Loop:
    jecxz FN_Done
    xor edx, edx
    div ebx                            ; edx = last digit
    add dl, '0'
    dec edi
    mov [edi], dl
    dec ecx
    jmp FN_Loop
FN_Done:
    ret
FmtNum ENDP

; ============================================================================
;  DrawStr(x, y, pText, colour, align, font)
; ============================================================================
DrawStr PROC USES ebx, tx:DWORD, ty:DWORD, pStr:DWORD, clr:DWORD, algn:DWORD, hFnt:DWORD
    invoke SelectObject, g_hdcMem, hFnt
    invoke SetTextColor, g_hdcMem, clr
    invoke SetTextAlign, g_hdcMem, algn
    invoke lstrlenA, pStr
    invoke TextOutA, g_hdcMem, tx, ty, pStr, eax
    ret
DrawStr ENDP

; ============================================================================
;  DrawSprite(pSprite, rows, cols, x, y)
;  Draws a bitmap sprite with the brush that is currently selected.
;  Every set bit in a sprite row becomes a PIX x PIX square.
;  Each sprite pixel is a BYTE containing 0 or 1.
; ============================================================================
DrawSprite PROC USES eax ebx esi edi, pSprite:DWORD, nRows:DWORD, nCols:DWORD, sx:DWORD, sy:DWORD
    LOCAL row:DWORD
    LOCAL col:DWORD

    ; The sprite is stored as simple 0 and 1 bytes.
    mov esi, pSprite
    mov row, 0

DSp_Row:
    mov eax, row
    cmp eax, nRows
    jge DSp_Done

    mov col, 0
DSp_Col:
    mov eax, col
    cmp eax, nCols
    jge DSp_NextRow

    ; Draw a square only when this pixel contains 1.
    cmp BYTE PTR [esi], 1
    jne DSp_Skip

    ; Screen X = starting X + column * 3.
    mov eax, col
    add eax, col
    add eax, col
    add eax, sx

    ; Screen Y = starting Y + row * 3.
    mov edi, row
    add edi, row
    add edi, row
    add edi, sy

    invoke PatBlt, g_hdcMem, eax, edi, PIX, PIX, PATCOPY

DSp_Skip:
    inc esi
    inc col
    jmp DSp_Col

DSp_NextRow:
    inc row
    jmp DSp_Row

DSp_Done:
    ret
DrawSprite ENDP

; ============================================================================
;  WndProc  -  window procedure (stack-frame parameters)
; ============================================================================
WndProc PROC USES ebx esi edi, hWnd:DWORD, uMsg:DWORD, wParam:DWORD, lParam:DWORD
    mov eax, uMsg
    cmp eax, WM_DESTROY
    je WP_Destroy
    cmp eax, WM_ERASEBKGND
    je WP_Erase
    invoke DefWindowProcA, hWnd, uMsg, wParam, lParam
    ret
WP_Erase:
    mov eax, 1                         ; we repaint everything ourselves
    ret
WP_Destroy:
    invoke PostQuitMessage, 0
    xor eax, eax
    ret
WndProc ENDP

; ============================================================================
;  PollInput  -  GetAsyncKeyState -> g_keys (held) and g_keysNew (just pressed)
;  Keys are only read while our window is in the foreground.
; ============================================================================
PollInput PROC USES ebx
    xor ebx, ebx
    invoke GetForegroundWindow
    cmp eax, g_hwnd
    jne PI_Store
    ; Check left arrow or A.
    invoke GetAsyncKeyState, VK_LEFT
    test eax, 8000h
    jnz PI_Left
    invoke GetAsyncKeyState, 'A'
    test eax, 8000h
    jz PI_RightCheck
PI_Left:
    or ebx, KEY_LEFT
PI_RightCheck:
    ; Check right arrow or D.
    invoke GetAsyncKeyState, VK_RIGHT
    test eax, 8000h
    jnz PI_Right
    invoke GetAsyncKeyState, 'D'
    test eax, 8000h
    jz PI_FireCheck
PI_Right:
    or ebx, KEY_RIGHT
PI_FireCheck:
    ; Check Space or the Up arrow to fire.
    invoke GetAsyncKeyState, VK_SPACE
    test eax, 8000h
    jnz PI_Fire
    invoke GetAsyncKeyState, VK_UP
    test eax, 8000h
    jz PI_PauseCheck
PI_Fire:
    or ebx, KEY_FIRE
PI_PauseCheck:
    ; Check P to pause or resume.
    invoke GetAsyncKeyState, 'P'
    test eax, 8000h
    jz PI_EnterCheck
    or ebx, KEY_PAUSE
PI_EnterCheck:
    ; Check Enter.
    invoke GetAsyncKeyState, VK_RETURN
    test eax, 8000h
    jz PI_EscapeCheck
    or ebx, KEY_ENTER
PI_EscapeCheck:
    ; Check Escape.
    invoke GetAsyncKeyState, VK_ESCAPE
    test eax, 8000h
    jz PI_Store
    or ebx, KEY_ESC
PI_Store:
    mov eax, g_prevKeys
    not eax
    and eax, ebx                       ; bits that are down now but were not before
    mov g_keysNew, eax
    mov g_keys, ebx
    mov g_prevKeys, ebx
    ret
PollInput ENDP

; ============================================================================
;  BuildBackground  -  vertical space gradient, drawn once into g_hdcBg
; ============================================================================
BuildBackground PROC USES ebx esi edi
    LOCAL hbr:DWORD, hold:DWORD
    xor ebx, ebx                       ; band number
BB_Loop:
    cmp ebx, BG_BANDS
    jae BB_Done
    mov eax, ebx                       ; red = 4 + band*24/bands
    mov ecx, 24
    mul ecx                            ; EAX = band * 24
    mov ecx, BG_BANDS
    div ecx                            ; EAX = (band * 24) / BG_BANDS
    add eax, 4
    mov esi, eax
    mov eax, ebx                       ; green = 4 + band*8/bands
    mov ecx, 8
    mul ecx
    mov ecx, BG_BANDS
    div ecx
    add eax, 4
    mov edi, eax
    mov eax, ebx                       ; blue = 22 + band*55/bands
    mov ecx, 55
    mul ecx
    mov ecx, BG_BANDS
    div ecx
    add eax, 22
    ; Build the Windows colour number: blue*65536 + green*256 + red.
    mov ecx, 65536
    mul ecx
    push eax                           ; save the blue part
    mov eax, edi                       ; green
    mov ecx, 256
    mul ecx
    pop edx                            ; restore the blue part
    or eax, edx
    or eax, esi                        ; add the red part
    invoke CreateSolidBrush, eax
    mov hbr, eax
    invoke SelectObject, g_hdcBg, hbr
    mov hold, eax
    mov eax, ebx
    mov ecx, BG_BAND_H
    mul ecx                            ; Y position = band * band height
    invoke PatBlt, g_hdcBg, 0, eax, SCR_W, BG_BAND_H, PATCOPY
    invoke SelectObject, g_hdcBg, hold
    invoke DeleteObject, hbr
    inc ebx
    jmp BB_Loop
BB_Done:
    ret
BuildBackground ENDP

; ============================================================================
;  DRAWING ROUTINES  (all draw into the back buffer g_hdcMem)
; ============================================================================
DrawStars PROC USES ebx esi edi
    mov esi, OFFSET g_stars
    mov edi, NUM_STARS
DSt_Loop:
    mov ebx, (STAR PTR [esi]).speed    ; speed 1..3 -> dark grey .. white
    dec ebx
    mov eax, ebx
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    invoke PatBlt, g_hdcMem, (STAR PTR [esi]).sx, (STAR PTR [esi]).sy, 2, 2, PATCOPY
    add esi, SIZEOF STAR
    dec edi
    jnz DSt_Loop
    ret
DrawStars ENDP

DrawUfo PROC
    cmp g_ufoActive, 0
    je DU_Done
    mov eax, BR_RED
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    invoke DrawSprite, OFFSET spr_ufo, 7, 16, g_ufoX, UFO_Y
DU_Done:
    ret
DrawUfo ENDP

DrawAliens PROC USES ebx esi edi
    LOCAL row:DWORD, col:DWORD
    mov row, 0
DA_Row:
    cmp row, GRID_ROWS
    jae DA_Done
    mov col, 0
DA_Col:
    cmp col, GRID_COLS
    jae DA_NextRow
    mov eax, row
    mov ecx, GRID_COLS
    mul ecx                            ; row * number of columns
    add eax, col                       ; add this column number
    mov esi, OFFSET g_aliens
    mov edx, eax
    add edx, edx                       ; multiply alien number by 2
    add edx, edx                       ; multiply by 4
    add edx, edx                       ; multiply by 8 (ALIEN size)
    add esi, edx                       ; address of this alien
    cmp (ALIEN PTR [esi]).alive, 0
    je DA_NextCol
    mov ebx, (ALIEN PTR [esi]).kind
    mov eax, ebx
    add eax, eax                       ; kind * 2
    add eax, g_animFrame               ; sprite index = kind*2 + frame
    mov edi, g_sprTbl[eax*4]
    mov eax, g_kindBr[ebx*4]
    mov eax, eax
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    mov eax, col
    mov ecx, CELL_W
    mul ecx                            ; column * cell width
    add eax, g_gridX
    add eax, (CELL_W - ALIEN_W) / 2
    mov eax, row
    mov ecx, CELL_H
    mul ecx                            ; row * cell height
    mov ebx, eax
    add ebx, g_gridY
    invoke DrawSprite, edi, 8, 11, eax, ebx
DA_NextCol:
    inc col
    jmp DA_Col
DA_NextRow:
    inc row
    jmp DA_Row
DA_Done:
    ret
DrawAliens ENDP

DrawShields PROC USES ebx esi edi
    LOCAL bnk:DWORD, rw:DWORD
    mov eax, BR_GREEN
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    mov esi, OFFSET g_shields
    mov bnk, 0
DSh_Bunker:
    cmp bnk, 4
    jae DSh_Done
    mov rw, 0
DSh_Row:
    cmp rw, SH_ROWS
    jae DSh_NextBunker
    xor ebx, ebx
DSh_Col:
    cmp ebx, SH_COLS
    jae DSh_NextRow
    cmp BYTE PTR [esi], 0
    je DSh_Skip
    mov eax, bnk
    mov ecx, SH_SPACING
    mul ecx                            ; bunker number * bunker spacing
    add eax, SH_X0
    push eax                           ; save the bunker starting X
    mov eax, ebx
    mov ecx, SH_CELL
    mul ecx                            ; column * shield cell size
    mov edi, eax
    pop eax
    add eax, edi                       ; final X position
    mov eax, rw
    mov ecx, SH_CELL
    mul ecx                            ; row * shield cell size
    mov edi, eax
    add edi, SH_Y                      ; final Y position
    invoke PatBlt, g_hdcMem, eax, edi, SH_CELL, SH_CELL, PATCOPY
DSh_Skip:
    inc esi
    inc ebx
    jmp DSh_Col
DSh_NextRow:
    inc rw
    jmp DSh_Row
DSh_NextBunker:
    inc bnk
    jmp DSh_Bunker
DSh_Done:
    ret
DrawShields ENDP

DrawPlayer PROC
    cmp g_state, STATE_DYING
    je DP_Done
    cmp g_state, STATE_OVER
    je DP_Done
    cmp g_invuln, 0
    jle DP_Draw
    test g_frame, 4                    ; blink while invulnerable
    jnz DP_Done
DP_Draw:
    mov eax, BR_GREEN
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    invoke DrawSprite, OFFSET spr_player, 8, 13, g_playerX, PLAYER_Y
DP_Done:
    ret
DrawPlayer ENDP

DrawBullets PROC USES ebx esi edi
    mov esi, OFFSET g_bullets
    mov edi, MAX_BULLETS
DB_Loop:
    cmp (BULLET PTR [esi]).active, 0
    je DB_Next
    cmp (BULLET PTR [esi]).owner, 0
    jne DB_Alien
    mov eax, BR_WHITE
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    invoke PatBlt, g_hdcMem, (BULLET PTR [esi]).bpx, (BULLET PTR [esi]).bpy, 3, 12, PATCOPY
    jmp DB_Next
DB_Alien:
    mov eax, BR_ORANGE
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    mov eax, (BULLET PTR [esi]).bpy
    mov ecx, 4
    xor edx, edx
    div ecx                            ; divide Y by 4
    and eax, 1                         ; zig-zag wobble
    add eax, (BULLET PTR [esi]).bpx
    invoke PatBlt, g_hdcMem, eax, (BULLET PTR [esi]).bpy, 4, 12, PATCOPY
DB_Next:
    add esi, SIZEOF BULLET
    dec edi
    jnz DB_Loop
    ret
DrawBullets ENDP

DrawParticles PROC USES ebx esi edi
    mov esi, OFFSET g_particles
    mov edi, MAX_PART
DPa_Loop:
    cmp (PARTICLE PTR [esi]).life, 0
    je DPa_Next
    mov ebx, (PARTICLE PTR [esi]).color
    mov eax, ebx
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    mov eax, 3
    cmp (PARTICLE PTR [esi]).life, 8
    jg DPa_Draw
    mov eax, 2                         ; particles shrink as they fade
DPa_Draw:
    invoke PatBlt, g_hdcMem, (PARTICLE PTR [esi]).px, (PARTICLE PTR [esi]).py, eax, eax, PATCOPY
DPa_Next:
    add esi, SIZEOF PARTICLE
    dec edi
    jnz DPa_Loop
    ret
DrawParticles ENDP

DrawHud PROC USES ebx
    ; ---- score / hi-score / wave
    mov eax, OFFSET bufScore
    add eax, 6
    invoke FmtNum, g_score, eax, 6
    invoke DrawStr, 12, 6, ADDR bufScore, COL_WHITE, TA_LEFT, g_fontSmall
    mov ebx, g_hsScores                ; best saved score, or current if higher
    cmp ebx, g_score
    jae DH_Hi
    mov ebx, g_score
DH_Hi:
    mov eax, OFFSET bufHi
    add eax, 9
    invoke FmtNum, ebx, eax, 6
    invoke DrawStr, SCR_W / 2, 6, ADDR bufHi, COL_YELLOW, TA_CENTER, g_fontSmall
    mov eax, OFFSET bufWaveHud
    add eax, 5
    invoke FmtNum, g_wave, eax, 2
    invoke DrawStr, SCR_W - 12, 6, ADDR bufWaveHud, COL_CYAN, TA_RIGHT, g_fontSmall
    ; ---- separator lines
    mov eax, BR_DGRAY
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    invoke PatBlt, g_hdcMem, 0, 32, SCR_W, 1, PATCOPY
    mov eax, BR_GREEN
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    invoke PatBlt, g_hdcMem, 0, 626, SCR_W, 2, PATCOPY
    ; ---- lives
    invoke DrawStr, 12, 632, ADDR sLives, COL_WHITE, TA_LEFT, g_fontSmall
    mov eax, BR_GREEN
    invoke SelectObject, g_hdcMem, g_brushes[eax*4]
    xor ebx, ebx
DH_Life:
    cmp ebx, g_lives
    jge DH_LifeDone
    mov eax, ebx
    mov ecx, 46
    mul ecx                            ; space each life icon by 46 pixels
    add eax, 92
    invoke DrawSprite, OFFSET spr_player, 8, 13, eax, 633
    inc ebx
    jmp DH_Life
DH_LifeDone:
    ; ---- floating bonus text for the UFO
    cmp g_popTimer, 0
    jle DH_NoPop
    mov eax, OFFSET bufPop
    add eax, 1
    invoke FmtNum, g_popPts, eax, 3
    invoke DrawStr, g_popX, g_popY, ADDR bufPop, COL_RED, TA_CENTER, g_fontSmall
DH_NoPop:
IF SHOW_DEBUG
    mov eax, OFFSET bufDbg
    add eax, 2
    invoke FmtNum, g_frame, eax, 6
    invoke DrawStr, SCR_W - 6, SCR_H - 24, ADDR bufDbg, COL_GRAY, TA_RIGHT, g_fontSmall
ENDIF
    ret
DrawHud ENDP

DrawOverlay PROC USES ebx
    cmp g_state, STATE_READY
    je DO_Ready
    cmp g_state, STATE_PAUSED
    je DO_Paused
    cmp g_state, STATE_OVER
    je DO_Over
    ret
DO_Ready:
    mov eax, OFFSET bufWaveBig
    add eax, 5
    invoke FmtNum, g_wave, eax, 2
    invoke DrawStr, SCR_W / 2, 280, ADDR bufWaveBig, COL_CYAN, TA_CENTER, g_fontBig
    invoke DrawStr, SCR_W / 2, 340, ADDR sReady, COL_WHITE, TA_CENTER, g_fontSmall
    ret
DO_Paused:
    invoke DrawStr, SCR_W / 2, 280, ADDR sPaused, COL_YELLOW, TA_CENTER, g_fontBig
    invoke DrawStr, SCR_W / 2, 340, ADDR sResume, COL_WHITE, TA_CENTER, g_fontSmall
    ret
DO_Over:
    invoke DrawStr, SCR_W / 2, 250, ADDR sOver, COL_RED, TA_CENTER, g_fontBig
    mov eax, OFFSET bufFinal
    add eax, 12
    invoke FmtNum, g_score, eax, 6
    invoke DrawStr, SCR_W / 2, 315, ADDR bufFinal, COL_WHITE, TA_CENTER, g_fontSmall
    cmp g_stateTimer, 0
    jg DO_OverDone
    test g_frame, 32                   ; blinking prompt
    jz DO_OverDone
    invoke DrawStr, SCR_W / 2, 360, ADDR sEnter, COL_YELLOW, TA_CENTER, g_fontSmall
DO_OverDone:
    ret
DrawOverlay ENDP

; ============================================================================
;  Render  -  compose the frame in the back buffer, then BitBlt to the window
; ============================================================================
Render PROC USES ebx esi edi
    LOCAL hdcWin:DWORD
    invoke BitBlt, g_hdcMem, 0, 0, SCR_W, SCR_H, g_hdcBg, 0, 0, SRCCOPY
    call DrawStars
    call DrawUfo
    call DrawAliens
    call DrawShields
    call DrawPlayer
    call DrawBullets
    call DrawParticles
    call DrawHud
    call DrawOverlay
    invoke GetDC, g_hwnd
    mov hdcWin, eax
    invoke BitBlt, hdcWin, 0, 0, SCR_W, SCR_H, g_hdcMem, 0, 0, SRCCOPY
    invoke ReleaseDC, g_hwnd, hdcWin
    ret
Render ENDP

; ============================================================================
;  RunGame  -  open the window, run the game until it ends, return the score
; ============================================================================
RunGame PROC USES ebx esi edi
    LOCAL rc:MY_RECT
    LOCAL wnd_w:DWORD, wnd_h:DWORD

    invoke GetModuleHandleA, 0
    mov g_hInst, eax

    cmp g_registered, 0                ; register the window class only once
    jne RG_ClassOk
    mov g_wc.cbSize, SIZEOF MY_WNDCLASSEX
    mov g_wc.style, 0
    mov g_wc.lpfnWndProc, OFFSET WndProc
    mov g_wc.cbClsExtra, 0
    mov g_wc.cbWndExtra, 0
    mov eax, g_hInst
    mov g_wc.hInstance, eax
    mov g_wc.hIcon, 0
    mov g_wc.hbrBackground, 0
    mov g_wc.lpszMenuName, 0
    mov g_wc.lpszClassName, OFFSET szClass
    mov g_wc.hIconSm, 0
    invoke LoadCursorA, 0, IDC_ARROW
    mov g_wc.hCursor, eax
    invoke RegisterClassExA, ADDR g_wc
    mov g_registered, 1
RG_ClassOk:
    ; ---- size the window so the CLIENT area is exactly SCR_W x SCR_H
    mov rc.left, 0
    mov rc.top, 0
    mov rc.right, SCR_W
    mov rc.bottom, SCR_H
    invoke AdjustWindowRect, ADDR rc, WND_STYLE, 0
    mov eax, rc.right
    sub eax, rc.left
    mov wnd_w, eax
    mov eax, rc.bottom
    sub eax, rc.top
    mov wnd_h, eax
    invoke GetSystemMetrics, 0         ; centre on screen
    sub eax, wnd_w
    sar eax, 1
    mov ebx, eax
    invoke GetSystemMetrics, 1
    sub eax, wnd_h
    sar eax, 1
    mov esi, eax
    cmp esi, 0
    jge RG_YOk
    xor esi, esi
RG_YOk:
    invoke CreateWindowExA, 0, ADDR szClass, ADDR szTitle, WND_STYLE, ebx, esi, wnd_w, wnd_h, 0, 0, g_hInst, 0
    mov g_hwnd, eax
    test eax, eax
    jnz RG_Created
    xor eax, eax
    ret
RG_Created:
    invoke ShowWindow, g_hwnd, 1
    invoke UpdateWindow, g_hwnd
    invoke SetForegroundWindow, g_hwnd

    ; ---- back buffer + background buffer
    invoke GetDC, g_hwnd
    mov esi, eax
    invoke CreateCompatibleDC, esi
    mov g_hdcMem, eax
    invoke CreateCompatibleBitmap, esi, SCR_W, SCR_H
    mov g_hbmMem, eax
    invoke SelectObject, g_hdcMem, g_hbmMem
    invoke CreateCompatibleDC, esi
    mov g_hdcBg, eax
    invoke CreateCompatibleBitmap, esi, SCR_W, SCR_H
    mov g_hbmBg, eax
    invoke SelectObject, g_hdcBg, g_hbmBg
    invoke ReleaseDC, g_hwnd, esi

    ; ---- brushes and fonts
    xor ebx, ebx
RG_Brush:
    cmp ebx, BR_COUNT
    jae RG_BrushDone
    invoke CreateSolidBrush, g_brushColors[ebx*4]
    mov g_brushes[ebx*4], eax
    inc ebx
    jmp RG_Brush
RG_BrushDone:
    invoke CreateFontA, 44, 0, 0, 0, 700, 0, 0, 0, 0, 0, 0, 4, 0, ADDR szFont
    mov g_fontBig, eax
    invoke CreateFontA, 22, 0, 0, 0, 700, 0, 0, 0, 0, 0, 0, 4, 0, ADDR szFont
    mov g_fontSmall, eax
    invoke SetBkMode, g_hdcMem, 1      ; TRANSPARENT text background
    call BuildBackground

    ; ---- start a new game
    call Game_Init
    mov g_prevKeys, -1                 ; keys already held at start are ignored
    invoke GetTickCount
    mov g_lastTick, eax
    call Render

    ; ---- main loop: pump messages, then run one frame every FRAME_MS
RG_Loop:
    invoke PeekMessageA, ADDR g_msg, 0, 0, 0, PM_REMOVE
    test eax, eax
    jz RG_NoMsg
    cmp g_msg.msgId, WM_QUIT
    je RG_Cleanup
    invoke TranslateMessage, ADDR g_msg
    invoke DispatchMessageA, ADDR g_msg
    jmp RG_Loop
RG_NoMsg:
    cmp g_state, STATE_QUIT
    je RG_Cleanup
    invoke GetTickCount
    mov ebx, eax
    mov ecx, ebx
    sub ecx, g_lastTick
    cmp ecx, FRAME_MS
    jb RG_Idle
    mov g_lastTick, ebx
    call PollInput
    call Game_Update
    call Render
    jmp RG_Loop
RG_Idle:
    invoke Sleep, 1
    jmp RG_Loop

    ; ---- clean up everything we created
RG_Cleanup:
    invoke DestroyWindow, g_hwnd
RG_Drain:                              ; swallow the WM_QUIT that DestroyWindow posts
    invoke PeekMessageA, ADDR g_msg, 0, 0, 0, PM_REMOVE
    test eax, eax
    jnz RG_Drain
    invoke DeleteDC, g_hdcMem
    invoke DeleteDC, g_hdcBg
    invoke DeleteObject, g_hbmMem
    invoke DeleteObject, g_hbmBg
    invoke DeleteObject, g_fontBig
    invoke DeleteObject, g_fontSmall
    xor ebx, ebx
RG_FreeBr:
    cmp ebx, BR_COUNT
    jae RG_Return
    invoke DeleteObject, g_brushes[ebx*4]
    inc ebx
    jmp RG_FreeBr
RG_Return:
    mov eax, g_score
    ret
RunGame ENDP

END
