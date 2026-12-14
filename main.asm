; ============================================================================
;  main.asm  --  program entry: Irvine32 console menu + game launcher
;  SPACE INVADERS - COAL Lab Semester Project (CEL324), Fall 2026
;  Bahria University, Islamabad
;  GitHub : <PASTE YOUR REPOSITORY LINK HERE>
;
;  Flow:  menu (Irvine32)  ->  RunGame (gfx.asm opens the graphical window)
;         ->  back here: final score, name entry, high-score table
;
;  Beginner overview:
;  1. ShowMenu prints the four choices.
;  2. ReadChar gets one key from the user.
;  3. CMP and JE select the requested option.
;  4. RunGame starts the graphics game and returns the final score in EAX.
;  5. AfterGame checks and saves a new high score when needed.
;  Irvine32 handles console input/output; INVOKE calls procedures in
;  the other source files using their declared parameter lists.
; ============================================================================
INCLUDE Irvine32.inc
OPTION CASEMAP:NONE
INCLUDE invaders.inc

.686
.model flat, stdcall
option casemap :none


.data
finalScore   DWORD 0
badFlag      DWORD 0
nameBuf      BYTE 20 DUP(0)
defName      BYTE "PLAYER", 0
sChoose      BYTE "  Choose an option [1-4]: ", 0
sBad         BYTE "  Invalid choice - please press 1, 2, 3 or 4.", 0Dh, 0Ah, 0
sScoreLbl    BYTE "  FINAL SCORE: ", 0
sNewHi       BYTE "  NEW HIGH SCORE!  Enter your name (max 15 characters): ", 0
sSaved       BYTE "  Saved to the Hall of Fame.", 0Dh, 0Ah, 0
sAnyKey      BYTE "  Press any key to return to the menu...", 0
sDot         BYTE ".  ", 0

; Text displayed by the menu and help screens. Each string ends with a new line.
menuMessage01      BYTE "   =================================================", 0Dh, 0Ah, 0
menuMessage02      BYTE "            S P A C E    I N V A D E R S", 0Dh, 0Ah, 0
menuMessage03      BYTE "   =================================================", 0Dh, 0Ah, 0
menuMessage04      BYTE "       COAL Lab Project - Bahria University Islamabad", 0Dh, 0Ah, 0
menuMessage05      BYTE "            /\  /\            (o o)          .-.", 0Dh, 0Ah, 0
menuMessage06      BYTE "           /  \/  \          /|   |\        (o o)", 0Dh, 0Ah, 0
menuMessage07      BYTE "           \_/\/\_/           ^   ^          ^ ^", 0Dh, 0Ah, 0
menuMessage08      BYTE "       [1]  Start Game", 0Dh, 0Ah, 0
menuMessage09      BYTE "       [2]  How to Play", 0Dh, 0Ah, 0
menuMessage10      BYTE "       [3]  High Scores", 0Dh, 0Ah, 0
menuMessage11      BYTE "       [4]  Exit", 0Dh, 0Ah, 0
menuMessage12      BYTE "  ==================== HOW TO PLAY ====================", 0Dh, 0Ah, 0
menuMessage13      BYTE "   LEFT / RIGHT  or  A / D   :  move your ship", 0Dh, 0Ah, 0
menuMessage14      BYTE "   SPACE  or  UP ARROW       :  fire (3 shots at once)", 0Dh, 0Ah, 0
menuMessage15      BYTE "   P                         :  pause / resume", 0Dh, 0Ah, 0
menuMessage16      BYTE "   ESC                       :  quit to this menu", 0Dh, 0Ah, 0
menuMessage17      BYTE "   Destroy every alien to clear the wave.", 0Dh, 0Ah, 0
menuMessage18      BYTE "   Squid = 30 pts   Crab = 20 pts   Octopus = 10 pts", 0Dh, 0Ah, 0
menuMessage19      BYTE "   The red UFO gives 50 - 300 bonus points.", 0Dh, 0Ah, 0
menuMessage20      BYTE "   Shields protect you but crumble under fire.", 0Dh, 0Ah, 0
menuMessage21      BYTE "   Extra life at 1500 points and every 2000 after.", 0Dh, 0Ah, 0
menuMessage22      BYTE "   Do not let the aliens reach the ground!", 0Dh, 0Ah, 0
menuMessage23      BYTE "   Tip: click the game window if the keys do not respond.", 0Dh, 0Ah, 0
menuMessage24      BYTE "  ================== HALL OF FAME ==================", 0Dh, 0Ah, 0
menuMessage25      BYTE "  ====================  GAME OVER  ====================", 0Dh, 0Ah, 0
menuMessage26      BYTE "  Launching the game window...", 0Dh, 0Ah, 0
menuMessage27      BYTE "  (Click the game window if the keys do not respond.)", 0Dh, 0Ah, 0

.code
; ----------------------------------------------------------------------------
;  ShowMenu  -  title screen and options
; ----------------------------------------------------------------------------
ShowMenu PROC
    mov eax, white + (black * 16)
    call SetTextColor
    call Clrscr
    call Crlf
    mov eax, yellow
    call SetTextColor
    mov edx, OFFSET menuMessage01
    call WriteString
    mov eax, lightCyan
    call SetTextColor
    mov edx, OFFSET menuMessage02
    call WriteString
    mov eax, yellow
    call SetTextColor
    mov edx, OFFSET menuMessage03
    call WriteString
    mov eax, lightGreen
    call SetTextColor
    mov edx, OFFSET menuMessage04
    call WriteString
    call Crlf
    mov eax, lightMagenta
    call SetTextColor
    mov edx, OFFSET menuMessage05
    call WriteString
    mov eax, lightMagenta
    call SetTextColor
    mov edx, OFFSET menuMessage06
    call WriteString
    mov eax, lightMagenta
    call SetTextColor
    mov edx, OFFSET menuMessage07
    call WriteString
    call Crlf
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage08
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage09
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage10
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage11
    call WriteString
    call Crlf
    cmp badFlag, 0                     ; input validation message
    je SM_NoBad
    mov eax, lightRed
    call SetTextColor
    mov edx, OFFSET sBad
    call WriteString
    mov badFlag, 0
SM_NoBad:
    mov eax, yellow
    call SetTextColor
    mov edx, OFFSET sChoose
    call WriteString
    ret
ShowMenu ENDP

; ----------------------------------------------------------------------------
;  ShowHelp
; ----------------------------------------------------------------------------
ShowHelp PROC
    mov eax, white + (black * 16)
    call SetTextColor
    call Clrscr
    call Crlf
    mov eax, yellow
    call SetTextColor
    mov edx, OFFSET menuMessage12
    call WriteString
    call Crlf
    mov eax, lightCyan
    call SetTextColor
    mov edx, OFFSET menuMessage13
    call WriteString
    mov eax, lightCyan
    call SetTextColor
    mov edx, OFFSET menuMessage14
    call WriteString
    mov eax, lightCyan
    call SetTextColor
    mov edx, OFFSET menuMessage15
    call WriteString
    mov eax, lightCyan
    call SetTextColor
    mov edx, OFFSET menuMessage16
    call WriteString
    call Crlf
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage17
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage18
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage19
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage20
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage21
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET menuMessage22
    call WriteString
    call Crlf
    mov eax, lightGray
    call SetTextColor
    mov edx, OFFSET menuMessage23
    call WriteString
    call Crlf
    mov eax, yellow
    call SetTextColor
    mov edx, OFFSET sAnyKey
    call WriteString
    call ReadChar
    ret
ShowHelp ENDP

; ----------------------------------------------------------------------------
;  ShowScores  -  Hall of Fame (top 5)
; ----------------------------------------------------------------------------
ShowScores PROC
    mov eax, white + (black * 16)
    call SetTextColor
    call Clrscr
    call Crlf
    mov eax, yellow
    call SetTextColor
    mov edx, OFFSET menuMessage24
    call WriteString
    call Crlf
    mov esi, OFFSET g_hsNames
    mov edi, OFFSET g_hsScores
    mov ebx, 1                         ; rank
    mov ecx, 5
SS_Loop:
    push ecx
    mov eax, lightCyan
    call SetTextColor
    mov al, ' '
    call WriteChar
    call WriteChar
    mov eax, ebx
    call WriteDec
    mov edx, OFFSET sDot
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, esi
    call WriteString                   ; name
    ; Find the name length so the score column lines up.
    INVOKE Str_length, esi
    mov ecx, 16
    sub ecx, eax
    jle SS_NoPad
SS_Pad:
    mov al, ' '
    call WriteChar
    dec ecx
    jnz SS_Pad
SS_NoPad:
    mov eax, yellow
    call SetTextColor
    mov eax, [edi]
    call WriteDec                      ; score
    call Crlf
    add esi, 16
    add edi, 4
    inc ebx
    pop ecx
    dec ecx
    jnz SS_Loop
    call Crlf
    mov eax, lightGray
    call SetTextColor
    mov edx, OFFSET sAnyKey
    call WriteString
    call ReadChar
    ret
ShowScores ENDP

; ----------------------------------------------------------------------------
;  AfterGame  -  show the result, ask for a name when the score qualifies
; ----------------------------------------------------------------------------
AfterGame PROC
    mov eax, white + (black * 16)
    call SetTextColor
    call Clrscr
    call Crlf
    mov eax, lightRed
    call SetTextColor
    mov edx, OFFSET menuMessage25
    call WriteString
    call Crlf
    mov eax, lightCyan
    call SetTextColor
    mov edx, OFFSET sScoreLbl
    call WriteString
    mov eax, finalScore
    call WriteDec
    call Crlf
    call Crlf
    ; EAX becomes 1 if this score belongs in the top five; otherwise 0.
    INVOKE Score_Qualifies, finalScore
    test eax, eax
    jz AG_NoHi
    mov eax, yellow
    call SetTextColor
    mov edx, OFFSET sNewHi
    call WriteString
    mov eax, white
    call SetTextColor
    mov edx, OFFSET nameBuf
    mov ecx, 15
    call ReadString                    ; EAX = number of characters typed
    test eax, eax
    jnz AG_HaveName
    INVOKE Str_copy, ADDR defName, ADDR nameBuf   ; empty input -> "PLAYER"
AG_HaveName:
    INVOKE Score_Insert, ADDR nameBuf, finalScore
    INVOKE Score_Save
    mov eax, lightGreen
    call SetTextColor
    mov edx, OFFSET sSaved
    call WriteString
AG_NoHi:
    call Crlf
    mov eax, lightGray
    call SetTextColor
    mov edx, OFFSET sAnyKey
    call WriteString
    call ReadChar
    ret
AfterGame ENDP

; ----------------------------------------------------------------------------
;  main
; ----------------------------------------------------------------------------
main PROC
    call GetMseconds                   ; seed the game's own LCG
    INVOKE Game_Seed, eax
    INVOKE Score_Load
MenuTop:
    call ShowMenu
    call ReadChar                      ; AL = key pressed
    ; Compare the key with each menu choice.
    cmp al, '1'
    je MenuPlay
    cmp al, '2'
    je MenuHelp
    cmp al, '3'
    je MenuScores
    cmp al, '4'
    je MenuExit
    mov badFlag, 1                     ; anything else is rejected
    jmp MenuTop

MenuPlay:
    call GetMseconds                   ; fresh seed for every game
    INVOKE Game_Seed, eax
    mov eax, white + (black * 16)
    call SetTextColor
    call Clrscr
    mov eax, lightGreen
    call SetTextColor
    mov edx, OFFSET menuMessage26
    call WriteString
    mov eax, lightGray
    call SetTextColor
    mov edx, OFFSET menuMessage27
    call WriteString
    INVOKE RunGame                     ; returns the final score in EAX
    mov finalScore, eax
    call AfterGame
    jmp MenuTop

MenuHelp:
    call ShowHelp
    jmp MenuTop

MenuScores:
    call ShowScores
    jmp MenuTop

MenuExit:
    mov eax, white + (black * 16)
    call SetTextColor
    call Clrscr
    exit
main ENDP

END main
