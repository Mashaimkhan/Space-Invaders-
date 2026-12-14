; ============================================================================
;  game.asm  --  game state and ALL game logic (no drawing, no Win32 calls)
;  SPACE INVADERS - COAL Lab Semester Project (CEL324), Fall 2026
;  GitHub : <PASTE YOUR REPOSITORY LINK HERE>
;
;  Beginner-focused concepts: variables, structures, arrays, basic addressing,
;  MOV/ADD/SUB/CMP, conditional jumps, LOOP, MUL/DIV, CALL/RET, and procedures.
;  A few original calculations remain where changing them could alter gameplay.
; ============================================================================

OPTION CASEMAP:NONE
INCLUDE invaders.inc

; ---- prototypes of procedures that are called with INVOKE in this file ----
RandRange       PROTO :DWORD
SpawnBullet     PROTO :DWORD,:DWORD,:DWORD,:DWORD
SpawnExplosion  PROTO :DWORD,:DWORD,:DWORD,:DWORD
AddScore        PROTO :DWORD
ShieldHit       PROTO :DWORD,:DWORD
HitAliens       PROTO :DWORD,:DWORD
HitUfo          PROTO :DWORD,:DWORD
CountBullets    PROTO :DWORD

.data
; ------------------------------------------------------------ game state ---
g_state       DWORD 0
g_stateTimer  DWORD 0
g_score       DWORD 0
g_lives       DWORD 3
g_wave        DWORD 1
g_frame       DWORD 0
g_nextLife    DWORD 1500
g_keys        DWORD 0              ; keys currently held
g_keysNew     DWORD 0              ; keys pressed this frame (edge)

g_playerX     DWORD 300
g_cooldown    DWORD 0
g_invuln      DWORD 0

g_gridX       DWORD 40
g_gridY       DWORD 80
g_gridDir     DWORD 1
g_stepTimer   DWORD 30
g_animFrame   DWORD 0
g_alienCount  DWORD 55
g_fireTimer   DWORD 70

g_ufoActive   DWORD 0
g_ufoX        DWORD 0
g_ufoDir      DWORD 0
g_ufoTimer    DWORD 600
g_popTimer    DWORD 0
g_popX        DWORD 0
g_popY        DWORD 0
g_popPts      DWORD 0

g_rng         DWORD 1

; ---------------------------------------------------------------- arrays ---
g_aliens      ALIEN ALIEN_COUNT DUP(<>)
g_bullets     BULLET MAX_BULLETS DUP(<>)
g_particles   PARTICLE MAX_PART DUP(<>)
g_stars       STAR NUM_STARS DUP(<>)
g_shields     BYTE SH_TOTAL DUP(0)       ; 4 bunkers x 7 rows x 11 cols

; ---------------------------------------------------------------- tables ---
g_rowKind     BYTE 0, 1, 1, 2, 2                    ; alien type of each row
g_points      DWORD 30, 20, 10                      ; score per alien type
g_kindBr      DWORD BR_MAGENTA, BR_CYAN, BR_YELLOW  ; explosion/alien colours
g_ufoPts      DWORD 50, 100, 150, 300

 ; bunker shape: 1 = solid block, 0 = empty space
; The same 7-row shape is copied into all four bunkers.
 g_shieldShape BYTE 0,0,1,1,1,1,1,1,1,0,0
               BYTE 0,1,1,1,1,1,1,1,1,1,0
               BYTE 1,1,1,1,1,1,1,1,1,1,1
               BYTE 1,1,1,1,1,1,1,1,1,1,1
               BYTE 1,1,1,1,1,1,1,1,1,1,1
               BYTE 1,1,1,1,0,0,0,1,1,1,1
               BYTE 1,1,1,0,0,0,0,0,1,1,1

.code
; ============================================================================
;  RANDOM NUMBERS  -  linear congruential generator (own implementation)
;      seed = seed * 1664525 + 1013904223       (mod 2^32)
; ============================================================================
Game_Seed PROC, seed:DWORD
    mov eax, seed
    or eax, 1
    mov g_rng, eax
    ret
Game_Seed ENDP

Rand32 PROC USES ebx
    mov eax, g_rng
    mov ebx, 1664525
    mul ebx                         ; low 32 bits match the original IMUL
    add eax, 1013904223
    mov g_rng, eax
    movzx eax, WORD PTR [g_rng+2]     ; use the upper 16 bits
    ret
Rand32 ENDP

; RandRange(n) -> EAX = random number in 0 .. n-1
RandRange PROC USES ecx edx, n:DWORD
    call Rand32
    mov ecx, n
    test ecx, ecx
    jz RR_Zero
    xor edx, edx
    div ecx
    mov eax, edx
    ret
RR_Zero:
    xor eax, eax
    ret
RandRange ENDP

; ============================================================================
;  SMALL HELPERS
; ============================================================================
ClearBullets PROC USES eax ecx edi
    mov edi, OFFSET g_bullets
    mov ecx, (MAX_BULLETS * SIZEOF BULLET) / 4
CB_ClearLoop:
    mov DWORD PTR [edi], 0
    add edi, 4
    loop CB_ClearLoop
    ret
ClearBullets ENDP

ClearParticles PROC USES eax ecx edi
    mov edi, OFFSET g_particles
    mov ecx, (MAX_PART * SIZEOF PARTICLE) / 4
CP_ClearLoop:
    mov DWORD PTR [edi], 0
    add edi, 4
    loop CP_ClearLoop
    ret
ClearParticles ENDP

ClearShields PROC USES eax ecx edi
    mov edi, OFFSET g_shields
    mov ecx, SH_TOTAL
CS_ClearLoop:
    mov BYTE PTR [edi], 0
    inc edi
    loop CS_ClearLoop
    ret
ClearShields ENDP

; Build the four bunkers by copying the simple 0/1 shape.
InitShields PROC USES eax ecx esi edi
    mov esi, OFFSET g_shieldShape
    mov edi, OFFSET g_shields
    mov ecx, SH_TOTAL
IS_CopyLoop:
    ; The shape has 77 values. Restart at its beginning after each bunker.
    mov eax, esi
    sub eax, OFFSET g_shieldShape
    cmp eax, SH_PER
    jb IS_CopyValue
    sub esi, SH_PER
IS_CopyValue:
    mov al, [esi]
    mov [edi], al
    inc esi
    inc edi
    loop IS_CopyLoop
    ret
InitShields ENDP

; AddScore(points): add to score, grant an extra life at the next threshold
AddScore PROC USES eax, pts:DWORD
    mov eax, pts
    add g_score, eax
    mov eax, g_score
    cmp eax, g_nextLife
    jb AS_Done
    add g_nextLife, 2000
    cmp g_lives, 5
    jge AS_Done
    inc g_lives
AS_Done:
    ret
AddScore ENDP

; CountBullets(owner) -> EAX = number of active bullets of that owner
CountBullets PROC USES ecx edx esi, own:DWORD
    xor eax, eax
    mov edx, own
    mov esi, OFFSET g_bullets
    mov ecx, MAX_BULLETS
CB_Loop:
    cmp (BULLET PTR [esi]).active, 0
    je CB_Next
    cmp (BULLET PTR [esi]).owner, edx
    jne CB_Next
    inc eax
CB_Next:
    add esi, SIZEOF BULLET
    loop CB_Loop
    ret
CountBullets ENDP

; SpawnBullet(x, y, dy, owner) -> EAX = 1 if a free slot was found
SpawnBullet PROC USES ecx esi, pxx:DWORD, pyy:DWORD, pdy:DWORD, powner:DWORD
    mov esi, OFFSET g_bullets
    mov ecx, MAX_BULLETS
SB_Find:
    cmp (BULLET PTR [esi]).active, 0
    je SB_Found
    add esi, SIZEOF BULLET
    loop SB_Find
    xor eax, eax
    ret
SB_Found:
    mov (BULLET PTR [esi]).active, 1
    mov eax, pxx
    mov (BULLET PTR [esi]).bpx, eax
    mov eax, pyy
    mov (BULLET PTR [esi]).bpy, eax
    mov eax, pdy
    mov (BULLET PTR [esi]).bdy, eax
    mov eax, powner
    mov (BULLET PTR [esi]).owner, eax
    mov eax, 1
    ret
SpawnBullet ENDP

; SpawnExplosion(x, y, brushIndex, count): particle burst
SpawnExplosion PROC USES eax ecx esi edi, ex:DWORD, ey:DWORD, ecol:DWORD, ecount:DWORD
    mov edi, ecount
SE_Loop:
    test edi, edi
    jz SE_Done
    mov esi, OFFSET g_particles
    mov ecx, MAX_PART
SE_Find:
    cmp (PARTICLE PTR [esi]).life, 0
    je SE_Got
    add esi, SIZEOF PARTICLE
    loop SE_Find
    jmp SE_Done                        ; no free particle left
SE_Got:
    invoke RandRange, 9
    sub eax, 4
    mov (PARTICLE PTR [esi]).vx, eax
    invoke RandRange, 9
    sub eax, 4
    mov (PARTICLE PTR [esi]).vy, eax
    mov eax, ex
    mov (PARTICLE PTR [esi]).px, eax
    mov eax, ey
    mov (PARTICLE PTR [esi]).py, eax
    mov eax, ecol
    mov (PARTICLE PTR [esi]).color, eax
    invoke RandRange, 16
    add eax, 10
    mov (PARTICLE PTR [esi]).life, eax
    dec edi
    jmp SE_Loop
SE_Done:
    ret
SpawnExplosion ENDP

; ============================================================================
;  WAVES
; ============================================================================
NewWave PROC USES eax ebx ecx edx esi
    mov esi, OFFSET g_aliens
    xor ebx, ebx                       ; row
NW_Row:
    cmp ebx, GRID_ROWS
    jae NW_RowsDone
    movzx edx, g_rowKind[ebx]          ; alien type for this row
    xor ecx, ecx
NW_Col:
    cmp ecx, GRID_COLS
    jae NW_ColsDone
    mov (ALIEN PTR [esi]).alive, 1
    mov (ALIEN PTR [esi]).kind, edx
    add esi, SIZEOF ALIEN
    inc ecx
    jmp NW_Col
NW_ColsDone:
    inc ebx
    jmp NW_Row
NW_RowsDone:
    mov g_alienCount, ALIEN_COUNT
    mov g_gridX, 40
    mov eax, g_wave                    ; later waves start lower
    dec eax
    cmp eax, 6
    jbe NW_WaveOK
    mov eax, 6                        ; maximum starting offset is 6
NW_WaveOK:
    mov ecx, 14
    mul ecx                           ; eax = (wave-1) * 14
    add eax, 80
    mov g_gridY, eax
    mov g_gridDir, 1
    mov g_stepTimer, 30
    mov g_animFrame, 0
    mov g_ufoActive, 0
    invoke RandRange, 400
    add eax, 500
    mov g_ufoTimer, eax
    mov g_fireTimer, 70
    call ClearBullets
    call InitShields
    ret
NewWave ENDP

Game_Init PROC USES eax ecx esi
    mov g_score, 0
    mov g_lives, 3
    mov g_wave, 1
    mov g_nextLife, 1500
    mov g_state, STATE_READY
    mov g_stateTimer, READY_TIME
    mov g_frame, 0
    mov g_popTimer, 0
    mov g_cooldown, 0
    mov g_invuln, 0
    mov g_keys, 0
    mov g_keysNew, 0
    mov g_playerX, (SCR_W - PLAYER_W) / 2
    call ClearParticles
    mov esi, OFFSET g_stars
    mov ecx, NUM_STARS
GI_Star:
    invoke RandRange, SCR_W
    mov (STAR PTR [esi]).sx, eax
    invoke RandRange, SCR_H
    mov (STAR PTR [esi]).sy, eax
    invoke RandRange, 3
    inc eax
    mov (STAR PTR [esi]).speed, eax
    add esi, SIZEOF STAR
    loop GI_Star
    call NewWave
    ret
Game_Init ENDP

; ============================================================================
;  PLAYER
; ============================================================================
PlayerHit PROC USES eax ecx edx
    dec g_lives
    mov eax, g_playerX
    add eax, PLAYER_W / 2
    invoke SpawnExplosion, eax, PLAYER_Y + 10, BR_GREEN, 34
    invoke SpawnExplosion, eax, PLAYER_Y + 10, BR_WHITE, 14
    call ClearBullets
    mov g_state, STATE_DYING
    mov g_stateTimer, 75
    ret
PlayerHit ENDP

UpdatePlayer PROC USES eax
    test g_keys, KEY_LEFT
    jz UPl_NoLeft
    sub g_playerX, PLAYER_SPEED
UPl_NoLeft:
    test g_keys, KEY_RIGHT
    jz UPl_NoRight
    add g_playerX, PLAYER_SPEED
UPl_NoRight:
    cmp g_playerX, 8                   ; keep inside the screen
    jge UPl_ClampR
    mov g_playerX, 8
UPl_ClampR:
    cmp g_playerX, SCR_W - PLAYER_W - 8
    jle UPl_Timers
    mov g_playerX, SCR_W - PLAYER_W - 8
UPl_Timers:
    cmp g_cooldown, 0
    jle UPl_Inv
    dec g_cooldown
UPl_Inv:
    cmp g_invuln, 0
    jle UPl_Fire
    dec g_invuln
UPl_Fire:
    cmp g_state, STATE_PLAY            ; no shooting while "get ready"
    jne UPl_Done
    test g_keys, KEY_FIRE
    jz UPl_Done
    cmp g_cooldown, 0
    jg UPl_Done
    invoke CountBullets, 0
    cmp eax, 3                         ; max 3 player shots on screen
    jge UPl_Done
    mov eax, g_playerX
    add eax, PLAYER_W / 2 - 1
    invoke SpawnBullet, eax, PLAYER_Y - 10, -10, 0
    mov g_cooldown, 12
UPl_Done:
    ret
UpdatePlayer ENDP

; ============================================================================
;  COLLISIONS
; ============================================================================
; ShieldHit(x, y) -> EAX = 1 if the point hit a shield block (block removed)
ShieldHit PROC USES ebx ecx edx esi edi, hx:DWORD, hy:DWORD
    LOCAL colv:DWORD
    mov eax, hy
    sub eax, SH_Y
    js SH_Miss
    cmp eax, SH_ROWS * SH_CELL
    jge SH_Miss
    xor edx, edx
    mov ecx, SH_CELL
    div ecx
    mov esi, eax                       ; esi = row inside bunker
    xor ebx, ebx                       ; bunker number
SH_Bunker:
    cmp ebx, 4
    jae SH_Miss
    mov eax, ebx
    mov ecx, SH_SPACING
    mul ecx
    add eax, SH_X0                     ; left edge of this bunker
    mov ecx, hx
    sub ecx, eax
    js SH_NextBunker
    cmp ecx, SH_COLS * SH_CELL
    jge SH_NextBunker
    mov eax, ecx
    xor edx, edx
    mov ecx, SH_CELL
    div ecx                            ; eax = column
    mov colv, eax
    mov eax, ebx
    mov ecx, SH_PER
    mul ecx
    mov edi, eax                       ; bunker * 77
    mov eax, esi
    mov ecx, SH_COLS
    mul ecx
    add edi, eax                       ; add row * 11
    mov eax, colv
    add edi, eax                       ; add column
    cmp g_shields[edi], 0
    je SH_NextBunker
    mov g_shields[edi], 0              ; destroy the block
    invoke RandRange, 3                ; randomly erode a neighbour too
    cmp eax, 0
    jne SH_TryRight
    cmp colv, 0
    jle SH_Hit
    mov g_shields[edi - 1], 0
    jmp SH_Hit
SH_TryRight:
    cmp eax, 1
    jne SH_Hit
    cmp colv, SH_COLS - 1
    jge SH_Hit
    mov g_shields[edi + 1], 0
SH_Hit:
    mov eax, 1
    ret
SH_NextBunker:
    inc ebx
    jmp SH_Bunker
SH_Miss:
    xor eax, eax
    ret
ShieldHit ENDP

; HitAliens(x, y) -> EAX = 1 if a player bullet at (x,y) killed an alien
HitAliens PROC USES ebx ecx edx esi edi, hx:DWORD, hy:DWORD
    mov eax, hx
    sub eax, g_gridX
    js HA_Miss
    xor edx, edx
    mov ecx, CELL_W
    div ecx                            ; eax = column, edx = offset in cell
    cmp eax, GRID_COLS
    jae HA_Miss
    cmp edx, ALIEN_W
    jae HA_Miss
    mov ebx, eax                       ; ebx = column
    mov eax, hy
    sub eax, g_gridY
    js HA_Miss
    xor edx, edx
    mov ecx, CELL_H
    div ecx                            ; eax = row
    cmp eax, GRID_ROWS
    jae HA_Miss
    cmp edx, ALIEN_H
    jae HA_Miss
    mov esi, eax                       ; esi = row
    mov ecx, GRID_COLS
    mul ecx                            ; eax = row * 11
    add eax, ebx                       ; eax = row*11 + col
    mov edi, eax
    add edi, edi                      ; index * 2
    add edi, edi                      ; index * 4
    add edi, edi                      ; index * 8 (ALIEN is 8 bytes)
    add edi, OFFSET g_aliens
    cmp (ALIEN PTR [edi]).alive, 0
    je HA_Miss
    mov (ALIEN PTR [edi]).alive, 0
    dec g_alienCount
    mov eax, (ALIEN PTR [edi]).kind
    mov eax, g_points[eax*4]
    invoke AddScore, eax
    mov eax, ebx                       ; explosion X = column * cell width
    mov ecx, CELL_W
    mul ecx
    add eax, g_gridX
    add eax, ALIEN_W / 2
    push eax                           ; save explosion X
    mov eax, esi                       ; explosion Y = row * cell height
    mov ecx, CELL_H
    mul ecx
    mov ecx, eax
    pop eax                            ; restore explosion X
    add ecx, g_gridY
    add ecx, ALIEN_H / 2
    mov edx, (ALIEN PTR [edi]).kind
    mov edx, g_kindBr[edx*4]
    invoke SpawnExplosion, eax, ecx, edx, 14
    mov eax, 1
    ret
HA_Miss:
    xor eax, eax
    ret
HitAliens ENDP

; HitUfo(x, y) -> EAX = 1 if the mystery ship was hit
HitUfo PROC USES ebx ecx edx, hx:DWORD, hy:DWORD
    cmp g_ufoActive, 0
    je HU_Miss
    mov eax, hy
    cmp eax, UFO_Y
    jl HU_Miss
    cmp eax, UFO_Y + UFO_H
    jg HU_Miss
    mov eax, hx
    cmp eax, g_ufoX
    jl HU_Miss
    mov ecx, g_ufoX
    add ecx, UFO_W
    cmp eax, ecx
    jg HU_Miss
    invoke RandRange, 4
    mov ebx, g_ufoPts[eax*4]           ; random bonus 50/100/150/300
    mov g_popPts, ebx
    invoke AddScore, ebx
    mov eax, g_ufoX
    add eax, UFO_W / 2
    mov g_popX, eax
    mov g_popY, UFO_Y + 22
    mov g_popTimer, 70
    invoke SpawnExplosion, eax, UFO_Y + 10, BR_RED, 28
    invoke SpawnExplosion, eax, UFO_Y + 10, BR_YELLOW, 14
    mov g_ufoActive, 0
    mov eax, 1
    ret
HU_Miss:
    xor eax, eax
    ret
HitUfo ENDP

; ============================================================================
;  BULLETS
; ============================================================================
UpdateBullets PROC USES ebx edx esi edi
    mov esi, OFFSET g_bullets
    mov edi, MAX_BULLETS
UB_Loop:
    cmp (BULLET PTR [esi]).active, 0
    je UB_Next
    mov eax, (BULLET PTR [esi]).bdy
    add (BULLET PTR [esi]).bpy, eax
    mov ebx, (BULLET PTR [esi]).bpy    ; ebx = bullet y
    cmp ebx, 30
    jl UB_Kill
    cmp ebx, SCR_H - 30
    jg UB_Kill
    cmp (BULLET PTR [esi]).owner, 0
    jne UB_Alien

    ; ---- player bullet: shield, alien, UFO ----
    invoke ShieldHit, (BULLET PTR [esi]).bpx, ebx
    test eax, eax
    jnz UB_Kill
    invoke HitAliens, (BULLET PTR [esi]).bpx, ebx
    test eax, eax
    jnz UB_Kill
    invoke HitUfo, (BULLET PTR [esi]).bpx, ebx
    test eax, eax
    jnz UB_Kill
    jmp UB_Next

UB_Alien:                              ; ---- alien bullet: shield, player ----
    mov eax, ebx
    add eax, 10
    invoke ShieldHit, (BULLET PTR [esi]).bpx, eax
    test eax, eax
    jnz UB_Kill
    cmp g_invuln, 0                    ; blinking = invulnerable
    jg UB_Next
    mov eax, ebx
    add eax, 12
    cmp eax, PLAYER_Y + 4
    jl UB_Next
    cmp ebx, PLAYER_Y + PLAYER_H
    jg UB_Next
    mov eax, (BULLET PTR [esi]).bpx
    cmp eax, g_playerX
    jl UB_Next
    mov edx, g_playerX
    add edx, PLAYER_W
    cmp eax, edx
    jg UB_Next
    call PlayerHit
UB_Kill:
    mov (BULLET PTR [esi]).active, 0
UB_Next:
    add esi, SIZEOF BULLET
    dec edi
    jnz UB_Loop
    ret
UpdateBullets ENDP

; ============================================================================
;  ALIENS
; ============================================================================
; if the lowest alien reaches the shields they are wiped, if it reaches
; the cannon the invasion succeeded
CheckInvasion PROC USES ebx ecx edx esi
    mov ebx, GRID_ROWS - 1
CI_Row:
    cmp ebx, 0
    jl CI_Done
    xor ecx, ecx
CI_Col:
    cmp ecx, GRID_COLS
    jae CI_PrevRow
    mov esi, ecx
    mov eax, ebx
    mov ecx, GRID_COLS
    mul ecx
    add eax, esi
    cmp (ALIEN PTR [g_aliens + eax*8]).alive, 0
    jne CI_Found
    mov ecx, esi                       ; restore column after using ECX for multiply
    inc ecx
    jmp CI_Col
CI_PrevRow:
    dec ebx
    jmp CI_Row
CI_Found:
    mov eax, ebx
    mov ecx, CELL_H
    mul ecx
    add eax, g_gridY
    add eax, ALIEN_H                   ; eax = bottom of lowest alien
    cmp eax, SH_Y
    jl CI_Done
    call ClearShields
    cmp eax, PLAYER_Y - 6
    jl CI_Done
    mov g_lives, 1                     ; PlayerHit takes the last life
    call PlayerHit
CI_Done:
    ret
CheckInvasion ENDP

UpdateAliens PROC USES ebx ecx edx esi edi
    cmp g_alienCount, 0
    jle UA_Done
    dec g_stepTimer
    jg UA_Done
    ; ---- delay to the next step: fewer aliens = faster, higher wave = faster
    mov eax, g_alienCount
    mov ecx, 21
    mul ecx                           ; eax = alienCount * 21
    xor edx, edx
    mov ecx, ALIEN_COUNT
    div ecx
    add eax, 3
    mov ecx, g_wave
    dec ecx
    sub eax, ecx
    cmp eax, 2
    jge UA_TimerOK
    mov eax, 2                        ; never faster than every 2 frames
UA_TimerOK:
    mov g_stepTimer, eax
    ; ---- find leftmost (ebx) and rightmost (edi) occupied column ----
    mov ebx, GRID_COLS
    mov edi, -1
    xor ecx, ecx
UA_Col:
    cmp ecx, GRID_COLS
    jae UA_ColsDone
    xor edx, edx
UA_Row:
    cmp edx, GRID_ROWS
    jae UA_NextCol
    mov esi, ecx                       ; save column
    push edx                           ; save row (MUL changes EDX)
    mov eax, edx
    mov ecx, GRID_COLS
    mul ecx
    pop edx                            ; restore row
    add eax, esi
    mov ecx, esi                       ; restore column
    cmp (ALIEN PTR [g_aliens + eax*8]).alive, 0
    je UA_NoAlien
    cmp ecx, ebx
    jge UA_NotMin
    mov ebx, ecx
UA_NotMin:
    cmp ecx, edi
    jle UA_NotMax
    mov edi, ecx
UA_NotMax:
    jmp UA_NextCol
UA_NoAlien:
    inc edx
    jmp UA_Row
UA_NextCol:
    inc ecx
    jmp UA_Col
UA_ColsDone:
    mov eax, ebx
    mov ecx, CELL_W
    mul ecx
    mov ebx, eax
    add ebx, g_gridX                   ; left edge of formation
    mov eax, edi
    mov ecx, CELL_W
    mul ecx
    mov edi, eax
    add edi, g_gridX
    add edi, ALIEN_W                   ; right edge of formation
    cmp g_gridDir, 0
    jl UA_MoveLeft
    mov eax, STEP_X
    jmp UA_MoveReady
UA_MoveLeft:
    mov eax, -STEP_X
UA_MoveReady:
    add ebx, eax
    add edi, eax
    cmp ebx, 8
    jl UA_Drop
    cmp edi, SCR_W - 8
    jg UA_Drop
    add g_gridX, eax                   ; normal sideways step
    jmp UA_Anim
UA_Drop:
    neg g_gridDir                      ; hit a wall: reverse and move down
    add g_gridY, STEP_Y
    call CheckInvasion
UA_Anim:
    xor g_animFrame, 1                 ; toggle animation frame
UA_Done:
    ret
UpdateAliens ENDP

AlienFire PROC USES ebx ecx edx esi edi
    dec g_fireTimer
    jg AF_Done
    mov eax, g_wave                    ; time to next shot: 50 - 4*wave (min 14)
    add eax, eax                      ; multiply wave by 4
    add eax, eax
    mov ecx, 50
    sub ecx, eax
    cmp ecx, 14
    jge AF_DelayOK
    mov ecx, 14
AF_DelayOK:
    invoke RandRange, 30
    add eax, ecx
    mov g_fireTimer, eax
    invoke CountBullets, 1             ; limit simultaneous alien bullets
    mov ebx, eax                       ; save current alien bullet count
    mov ecx, g_wave
    mov eax, ecx
    mov ecx, 2
    xor edx, edx
    div ecx                            ; eax = wave / 2
    mov ecx, eax
    add ecx, 3
    cmp ecx, 6
    jle AF_Limit
    mov ecx, 6
AF_Limit:
    cmp ebx, ecx
    jge AF_Done
    mov edi, 12                        ; try up to 12 random columns
AF_Try:
    invoke RandRange, GRID_COLS
    mov ebx, eax                       ; ebx = chosen column
    mov ecx, GRID_ROWS - 1
AF_Row:
    cmp ecx, 0
    jl AF_NextTry
    mov esi, ecx                       ; save row
    mov eax, ecx
    mov ecx, GRID_COLS
    mul ecx
    add eax, ebx
    cmp (ALIEN PTR [g_aliens + eax*8]).alive, 0
    jne AF_Spawn
    mov ecx, esi                       ; restore row
    dec ecx
    jmp AF_Row
AF_NextTry:
    dec edi
    jnz AF_Try
    jmp AF_Done
AF_Spawn:                              ; lowest living alien of that column fires
    mov eax, ebx                       ; bullet X = alien column position
    mov ecx, CELL_W
    mul ecx
    add eax, g_gridX
    add eax, ALIEN_W / 2 - 1
    push eax                           ; save bullet X
    mov eax, esi                       ; bullet Y = alien row position
    mov ecx, CELL_H
    mul ecx
    mov ecx, eax
    add ecx, g_gridY
    add ecx, ALIEN_H
    pop eax                            ; restore bullet X
    invoke SpawnBullet, eax, ecx, 4, 1
AF_Done:
    ret
AlienFire ENDP

; ============================================================================
;  UFO, STARS, PARTICLES
; ============================================================================
UpdateUfo PROC USES eax
    cmp g_ufoActive, 0
    jne UU_Move
    cmp g_alienCount, 8
    jle UU_Done
    dec g_ufoTimer
    jg UU_Done
    invoke RandRange, 2
    test eax, eax
    jz UU_FromLeft
    mov g_ufoX, SCR_W
    mov g_ufoDir, -3
    jmp UU_On
UU_FromLeft:
    mov g_ufoX, -UFO_W
    mov g_ufoDir, 3
UU_On:
    mov g_ufoActive, 1
    invoke RandRange, 600
    add eax, 700
    mov g_ufoTimer, eax
    jmp UU_Done
UU_Move:
    mov eax, g_ufoDir
    add g_ufoX, eax
    cmp g_ufoX, -UFO_W - 4
    jl UU_Off
    cmp g_ufoX, SCR_W + 4
    jg UU_Off
    jmp UU_Done
UU_Off:
    mov g_ufoActive, 0
UU_Done:
    ret
UpdateUfo ENDP

UpdateStars PROC USES eax ecx esi
    mov esi, OFFSET g_stars
    mov ecx, NUM_STARS
US_Loop:
    mov eax, (STAR PTR [esi]).speed
    add (STAR PTR [esi]).sy, eax
    cmp (STAR PTR [esi]).sy, SCR_H
    jl US_Next
    mov (STAR PTR [esi]).sy, 0
    invoke RandRange, SCR_W
    mov (STAR PTR [esi]).sx, eax
US_Next:
    add esi, SIZEOF STAR
    loop US_Loop
    ret
UpdateStars ENDP

UpdateParticles PROC USES eax ecx esi
    mov esi, OFFSET g_particles
    mov ecx, MAX_PART
UPa_Loop:
    cmp (PARTICLE PTR [esi]).life, 0
    je UPa_Next
    dec (PARTICLE PTR [esi]).life
    mov eax, (PARTICLE PTR [esi]).vx
    add (PARTICLE PTR [esi]).px, eax
    mov eax, (PARTICLE PTR [esi]).vy
    add (PARTICLE PTR [esi]).py, eax
UPa_Next:
    add esi, SIZEOF PARTICLE
    loop UPa_Loop
    ret
UpdateParticles ENDP

; ============================================================================
;  Game_Update  -  one frame of game logic (state machine)
; ============================================================================
Game_Update PROC USES ebx esi edi
    inc g_frame
    test g_keysNew, KEY_ESC            ; ESC always returns to the menu
    jz GU_NoEsc
    mov g_state, STATE_QUIT
    ret
GU_NoEsc:
    cmp g_popTimer, 0
    jle GU_NoPop
    dec g_popTimer
GU_NoPop:
    cmp g_state, STATE_PAUSED
    je GU_Paused
    call UpdateStars
    call UpdateParticles
    cmp g_state, STATE_READY
    je GU_Ready
    cmp g_state, STATE_PLAY
    je GU_Play
    cmp g_state, STATE_DYING
    je GU_Dying
    cmp g_state, STATE_OVER
    je GU_Over
    ret

GU_Paused:
    test g_keysNew, KEY_PAUSE
    jz GU_PausedRet
    mov g_state, STATE_PLAY
GU_PausedRet:
    ret

GU_Ready:                              ; "WAVE n - GET READY" banner
    call UpdatePlayer
    dec g_stateTimer
    jg GU_ReadyRet
    mov g_state, STATE_PLAY
GU_ReadyRet:
    ret

GU_Play:
    test g_keysNew, KEY_PAUSE
    jz GU_PlayGo
    mov g_state, STATE_PAUSED
    ret
GU_PlayGo:
    call UpdatePlayer
    call UpdateBullets
    cmp g_state, STATE_PLAY            ; the player may have been hit
    jne GU_PlayRet
    call UpdateAliens
    cmp g_state, STATE_PLAY            ; the aliens may have landed
    jne GU_PlayRet
    call UpdateUfo
    call AlienFire
    cmp g_alienCount, 0
    jne GU_PlayRet
    invoke AddScore, 100               ; wave cleared
    inc g_wave
    mov g_state, STATE_READY
    mov g_stateTimer, READY_TIME
    call NewWave
GU_PlayRet:
    ret

GU_Dying:
    dec g_stateTimer
    jg GU_DyingRet
    cmp g_lives, 0
    jle GU_ToOver
    mov g_playerX, (SCR_W - PLAYER_W) / 2   ; respawn with blinking shield
    mov g_invuln, 130
    mov g_cooldown, 0
    mov g_state, STATE_PLAY
    ret
GU_ToOver:
    mov g_state, STATE_OVER
    mov g_stateTimer, 70
GU_DyingRet:
    ret

GU_Over:
    cmp g_stateTimer, 0
    jle GU_OverKeys
    dec g_stateTimer
    ret
GU_OverKeys:
    mov eax, g_keysNew
    and eax, KEY_ENTER or KEY_FIRE
    jz GU_OverRet
    mov g_state, STATE_QUIT
GU_OverRet:
    ret
Game_Update ENDP

END
