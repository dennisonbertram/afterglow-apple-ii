; AFTERGLOW — 48K Apple II, documented NMOS 6502 instructions only.
; $0400/0800 low resolution pages, $0C00-1FFF scratch,
; $2000/4000 high resolution pages, $6000-BFFF player, code and data.
.setcpu "6502"
.segment "CODE"

KEY      = $c000
STROBE   = $c010
GRAPHICS = $c050
FULL     = $c052
PAGE1    = $c054
PAGE2    = $c055
LORES    = $c056
HIRES    = $c057

; Persistent state. The registers from $30 up belong to the active effect.
scene       = $10
frame       = $11
page        = $12
lead_phase  = $13
bass_phase  = $15
lead_step   = $17
bass_step   = $19
level       = $1b
tune        = $1c
target      = $1e
src         = $20
dst         = $22
link        = $24
tmp         = $26
phase       = $27
ptr         = $28
aux         = $2a
counter     = $2c
color       = $2d
angle       = $2e
mask        = $2f
SCENES      = 6

start:
    cld
    sei
    ldx #$ff
    txs
    lda #0
    ldx #$7f
:   sta $00,x
    dex
    bpl :-
    bit STROBE
    lda #$30
    sta speaker+1
    bit FULL
    jsr black
    bit PAGE1
    bit LORES
    bit GRAPHICS
    lda #0
enter:
    sta scene
    asl
    tax
    lda inits,x
    sta init+1
    lda inits+1,x
    sta init+2
    lda actions,x
    sta draw+1
    lda actions+1,x
    sta draw+2
    lda #0
    sta frame
    sta phase
    sta angle
    sta page
    sta counter
init:
    jsr $ffff
run_frame:
    jsr score
draw:
    jsr $ffff
    lda KEY
    bpl advance
    bit STROBE
    and #$7f
    cmp #' '
    beq next
    cmp #'R'
    beq restart
    cmp #'M'
    beq mute
    cmp #'P'
    beq pause
    sec
    sbc #'1'
    cmp #SCENES
    bcs advance
    jmp enter
pause:
    lda KEY
    bpl pause
    bit STROBE
    jmp advance
mute:
    lda speaker+1
    eor #$30
    sta speaker+1
    jmp advance
restart:
    lda #0
    jmp enter
advance:
    inc frame
    ldx scene
    lda frame
    cmp lengths,x
    bne run_frame
next:
    lda scene
    clc
    adc #1
    cmp #SCENES
    bcs restart
    jmp enter

; Clear low resolution, then clear both high resolution pages out of view.
black:
    lda #0
    ldx #0
:   sta $0400,x
    sta $0500,x
    sta $0600,x
    sta $0700,x
    inx
    bne :-
    rts
clear_hgr:
    jsr black
    bit PAGE1
    bit LORES
    ldx #$20
    lda #0
    sta dst
    tay
:   stx dst+1
:   sta (dst),y
    iny
    bne :-
    inx
    cpx #$60
    bne :--
    bit HIRES
    rts

; Switch the high resolution display to the page just drawn.
show:
    lda page
    beq :+
    bit PAGE2
    lda #0
    sta page
    rts
:   bit PAGE1
    lda #$20
    sta page
    rts

; Signed A times nonnegative X, divided by 128 toward zero. Two
; quarter-square lookups replace the usual eight shift-and-add passes.
; |A| <= 128, X <= 127, so both indices fit in an unsigned byte.
scale:
    sta $70
    stx $71
    ora #0                       ; callers may have last loaded X
    bpl :+
    eor #$ff
    clc
    adc #1
:   sta $72
    clc
    adc $71
    tay
    lda $71
    sec
    sbc $72
    bcs :+
    eor #$ff
    adc #1
:   tax
    lda qlo,y
    sec
    sbc qlo,x
    sta $72
    lda qhi,y
    sbc qhi,x
    ldx $72
    cpx #$80
    rol
    bit $70
    bpl :+
    eor #$ff
    clc
    adc #1
:   rts

.include "music.s"
.include "tide.s"
.include "orbit.s"
.include "lores.s"
.include "crystal.s"
.include "echo.s"
; Scene dispatch is kept in one place so keyboard cuts and the continuous
; show take exactly the same initialization path.
inits:   .word tide_init,orbit_init,vortex_init,crystal_init,mirage_init,echo_init
actions: .word tide,orbit,vortex,crystal,mirage,echo
lengths: .byte 128,128,128,128,128,0  ; zero uses all 256 values of frame
.include "score.inc"
.align 256
.include "tables.inc"
.include "art.inc"
.include "echo.inc"
