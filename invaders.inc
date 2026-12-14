IFNDEF __STD_MODEL__
__STD_MODEL__ EQU 1
.686
.model flat, stdcall
option casemap :none
ENDIF



; ============================================================================
;  invaders.inc  --  shared game settings, data layouts, and procedure names
;
;  This is a header file: it describes information used by more than one
;  ASM file. It does not run game instructions by itself.
;  SPACE INVADERS - COAL Lab Semester Project (CEL324), Fall 2026
;  Bahria University, Islamabad
;  GitHub : <PASTE YOUR REPOSITORY LINK HERE>
; ============================================================================

; ---------------------------------------------------------------- layout ---
SCR_W         EQU 640            ; client area width  (pixels)
SCR_H         EQU 660            ; client area height (pixels)
PIX           EQU 3              ; one sprite "pixel" = 3x3 screen pixels
FRAME_MS      EQU 15             ; minimum milliseconds between frames
SHOW_DEBUG    EQU 0              ; conditional assembly: 1 = show frame counter

; ---------------------------------------------------------- alien grid -----
GRID_COLS     EQU 11
GRID_ROWS     EQU 5
ALIEN_COUNT   EQU 55
CELL_W        EQU 44             ; horizontal distance between aliens
CELL_H        EQU 38             ; vertical distance between aliens
ALIEN_W       EQU 33             ; 11 sprite pixels * PIX
ALIEN_H       EQU 24             ;  8 sprite pixels * PIX
STEP_X        EQU 8              ; sideways step of the whole formation
STEP_Y        EQU 20             ; drop when the formation hits a wall

; --------------------------------------------------------------- player ----
PLAYER_W      EQU 39             ; 13 * PIX
PLAYER_H      EQU 24             ;  8 * PIX
PLAYER_Y      EQU 590
PLAYER_SPEED  EQU 5

; ------------------------------------------------------------------ UFO ----
UFO_W         EQU 48             ; 16 * PIX
UFO_H         EQU 21             ;  7 * PIX
UFO_Y         EQU 44

; -------------------------------------------------------------- shields ----
SH_COLS       EQU 11
SH_ROWS       EQU 7
SH_CELL       EQU 6              ; size of one shield block in pixels
SH_SPACING    EQU 150            ; distance between bunkers
SH_X0         EQU 62             ; x of the first bunker
SH_Y          EQU 500
SH_PER        EQU 77             ; cells per bunker (11 * 7)
SH_TOTAL      EQU 308            ; 4 bunkers * 77

; ----------------------------------------------------------- array sizes ---
MAX_BULLETS   EQU 14
MAX_PART      EQU 160
NUM_STARS     EQU 70

; ---------------------------------------------------------- game states ----
STATE_READY   EQU 0
STATE_PLAY    EQU 1
STATE_PAUSED  EQU 2
STATE_DYING   EQU 3
STATE_OVER    EQU 4
STATE_QUIT    EQU 5
READY_TIME    EQU 110

; ------------------------------------------------------------ key flags ----
KEY_LEFT      EQU 1
KEY_RIGHT     EQU 2
KEY_FIRE      EQU 4
KEY_PAUSE     EQU 8
KEY_ENTER     EQU 16
KEY_ESC       EQU 32

; --------------------------------------------------------- brush indices ---
BR_DGRAY      EQU 0              ; BR_DGRAY, BR_GRAY, BR_WHITE must stay together
BR_GRAY       EQU 1              ; (the starfield picks one by star speed)
BR_WHITE      EQU 2
BR_GREEN      EQU 3
BR_CYAN       EQU 4
BR_MAGENTA    EQU 5
BR_RED        EQU 6
BR_YELLOW     EQU 7
BR_ORANGE     EQU 8
BR_BLUE       EQU 9
BR_COUNT      EQU 10

; ------------------------------------------------------------ structures ---
; A STRUCT groups the values that belong to one game object.
; Example: one ALIEN has an alive flag, a type, and screen coordinates.
ALIEN STRUCT
    alive     DWORD ?
    kind      DWORD ?            ; 0 = squid, 1 = crab, 2 = octopus
ALIEN ENDS

BULLET STRUCT
    active    DWORD ?
    bpx       DWORD ?
    bpy       DWORD ?
    bdy       DWORD ?            ; signed vertical speed (negative = up)
    owner     DWORD ?            ; 0 = player, 1 = alien
BULLET ENDS

PARTICLE STRUCT
    life      DWORD ?
    px        DWORD ?
    py        DWORD ?
    vx        DWORD ?
    vy        DWORD ?
    color     DWORD ?            ; brush index
PARTICLE ENDS

STAR STRUCT
    sx        DWORD ?
    sy        DWORD ?
    speed     DWORD ?            ; 1..3 (parallax layers)
STAR ENDS

; ------------------------------------------------- data shared by modules --
; These variables are created in another ASM file. EXTERNDEF lets this file
; tell the assembler their names and data types so other files can use them.
EXTERNDEF g_state:DWORD
EXTERNDEF g_stateTimer:DWORD
EXTERNDEF g_score:DWORD
EXTERNDEF g_lives:DWORD
EXTERNDEF g_wave:DWORD
EXTERNDEF g_frame:DWORD
EXTERNDEF g_keys:DWORD
EXTERNDEF g_keysNew:DWORD
EXTERNDEF g_playerX:DWORD
EXTERNDEF g_invuln:DWORD
EXTERNDEF g_gridX:DWORD
EXTERNDEF g_gridY:DWORD
EXTERNDEF g_animFrame:DWORD
EXTERNDEF g_ufoActive:DWORD
EXTERNDEF g_ufoX:DWORD
EXTERNDEF g_popTimer:DWORD
EXTERNDEF g_popX:DWORD
EXTERNDEF g_popY:DWORD
EXTERNDEF g_popPts:DWORD
EXTERNDEF g_kindBr:DWORD
EXTERNDEF g_aliens:ALIEN
EXTERNDEF g_bullets:BULLET
EXTERNDEF g_particles:PARTICLE
EXTERNDEF g_stars:STAR
EXTERNDEF g_shields:BYTE
EXTERNDEF g_hsNames:BYTE
EXTERNDEF g_hsScores:DWORD

; ------------------------------------------------- procedures across modules
; PROTO lists a procedure name and its inputs before another file calls it.
Game_Seed        PROTO :DWORD
Game_Init        PROTO
Game_Update      PROTO
RunGame          PROTO
Score_Load       PROTO
Score_Save       PROTO
Score_Qualifies  PROTO :DWORD
Score_Insert     PROTO :DWORD,:DWORD
