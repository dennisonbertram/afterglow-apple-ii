; III & V. Two different texture mappers share the 40 x 48 colour pages.
; Each video byte holds two differently sampled texels, not a doubled row.
texlo = $1000
texhi = $1200
map_u = $1400
map_v = $1500
du = $30
dv = $31
uu = $32
vv = $33
sx = $34
sy = $35

lores_init:
    jsr black
    bit PAGE1
    bit LORES
    lda #4
    sta page
    rts
lores_show:
    lda page
    bne :+
    bit PAGE1
    lda #4
    sta page
    rts
:   bit PAGE2
    lda #0
    sta page
    rts

vortex_init:
    jsr lores_init
    ; Reflect a 24 by 28 quadrant into 48 by 56 on a 64-byte stride.
    ; The 64-entry ramp repeats twice around the throat.
    lda #<radii
    sta src
    lda #>radii
    sta src+1
    lda #<angles
    sta link
    lda #>angles
    sta link+1
    lda #$00
    sta dst
    lda #$27
    sta dst+1
    lda #$c0
    sta ptr
    lda #$26
    sta ptr+1
    ldx #28
@row:
    ldy #0
@cell:
    sty counter
    lda (link),y
    and #$c0
    sta aux
    cmp #$c0
    bne :+
    lda #$ff                    ; hole at the vanishing point
    sta uu
    sta vv
    bne @place
:   lda (src),y
    clc
    adc (link),y
    and #63
    ora aux
    sta uu
    lda (src),y
    sec
    sbc (link),y
    and #63
    ora aux
    sta vv
@place:
    tya
    clc
    adc #24
    tay
    lda uu
    sta (dst),y
    lda vv
    sta (ptr),y
    lda #23
    sec
    sbc counter
    tay
    lda uu
    sta (ptr),y
    lda vv
    sta (dst),y
    ldy counter
    iny
    cpy #24
    bne @cell
    .repeat 2,I
        lda src+4*I
        clc
        adc #24
        sta src+4*I
        bcc :+
        inc src+4*I+1
:
    .endrepeat
    lda dst
    clc
    adc #64
    sta dst
    bcc :+
    inc dst+1
:   lda ptr
    sec
    sbc #64
    sta ptr
    bcs :+
    dec ptr+1
:   dex
    beq :+
    jmp @row
:   ldx #0
@ramp:
    txa
    and #63
    tay
    lda spectrum,y
    cpx #128
    bcc @save
    tay
    lda shadow,y
    cpx #255
    bne @save
    lda #0
@save:
    sta texlo,x
    asl
    asl
    asl
    asl
    sta texhi,x
    lda #0
    sta texlo+$100,x
    sta texhi+$100,x
    inx
    bne @ramp
    rts

shadow: .byte 0,0,0,2,0,0,2,6,0,1,0,3,4,9,6,7
spectrum:
    .byte 0,0,0,2,2,2,6,6,6,7,7,15,15,15,14,14
    .byte 6,6,6,2,2,2,2,0,0,0,1,3,11,15,11,3
    .byte 1,1,0,0,0,1,1,1,9,9,9,13,13,15,15,11
    .byte 11,3,3,3,1,1,1,0,0,0,2,6,7,15,7,2

vortex:
    ; Fly toward the throat while its centre wanders on two sine waves.
    lda frame
    asl
    sta tmp
    asl
    clc
    adc frame
    tax
    lda sine,x
    lsr
    lsr
    lsr
    lsr
    lsr
    sta src
    ldx tmp
    lda sine,x
    lsr
    lsr
    lsr
    lsr
    lsr
    tax
    lda polar_lo,x
    ora src
    sta src
    lda polar_hi,x
    sta src+1
    lda frame
    asl
    clc
    adc frame
    eor #$ff
    and #63
    .repeat 4,I
        sta v_sample+4+I*19
        sta v_sample+12+I*19
    .endrepeat
    lda #0
    sta counter
v_row:
    ; The eight 16-bit LDX operands address a pair of texture rows.
    ; Patching them here eliminates two TAX instructions per screen byte.
    lda src
    .repeat 4,I
        sta v_sample+1+I*19
    .endrepeat
    clc
    adc #64
    .repeat 4,I
        sta v_sample+9+I*19
    .endrepeat
    lda src+1
    .repeat 4,I
        sta v_sample+2+I*19
    .endrepeat
    adc #0
    .repeat 4,I
        sta v_sample+10+I*19
    .endrepeat
    ldx counter
    lda gr_lo,x
    sta dst
    lda gr_hi,x
    clc
    adc page
    sta dst+1
    ldy #39
    pad 6
    jsr sample
v_sample:
    .repeat 4,I
        .assert (*-v_sample) = 19*I, error, "texture operand stride"
        ldx $2000,y
        lda texlo,x
        sta tmp
        ldx $2040,y
        lda texhi,x
        ora tmp
        sta (dst),y
        .if I < 3
            dey
        .endif
    .endrepeat
    pad 12
    jsr sample
    dey
    bpl v_sample
    lda src
    clc
    adc #128
    sta src
    bcc :+
    inc src+1
:   inc counter
    lda counter
    cmp #24
    beq :+
    jmp v_row
:   ldx #24
    jsr rest
    jmp lores_show
polar_lo: .byte $00,$40,$80,$c0,$00,$40,$80,$c0
polar_hi: .byte $20,$20,$20,$20,$21,$21,$21,$21

; V. A tiled, bevelled mosaic in 4.4 fixed point. The transformation
; separates into forty column offsets and forty-eight row offsets.
mirage_init:
    jsr lores_init
    ldx #0
@tile:
    txa
    and #15
    tay
    lda folded,y
    sta tmp
    txa
    lsr
    lsr
    lsr
    lsr
    tay
    lda mirror,y
    clc
    adc tmp
    tay
    lda enamel,y
    sta texlo,x
    sta texlo+$100,x
    asl
    asl
    asl
    asl
    sta texhi,x
    sta texhi+$100,x
    inx
    bne @tile
    rts
folded: .byte 0,2,4,6,6,4,2,0,0,2,4,6,6,4,2,0
mirror: .byte 0,1,2,3,4,5,6,7,7,6,5,4,3,2,1,0
enamel: .byte 15,14,6,2,0,1,3,11,15,13,9,1,0,2,7
mirage:
    lda frame
    asl
    sta angle
    asl
    clc
    adc frame
    tay
    lda sine,y
    lsr
    lsr
    lsr
    lsr
    clc
    adc #5
    sta sx
    tax
    ldy angle
    lda sine,y
    eor #$80
    jsr scale
    sta du
    jsr sample
    lda angle
    clc
    adc #64
    tay
    ldx sx
    lda sine,y
    eor #$80
    jsr scale
    sta dv
    jsr sample
    ; Each offset holds a 4-bit V, a spacer, then a 3-bit U. The spacer
    ; absorbs a carry from U when the two offsets are added. This keeps
    ; the neighbouring tile aligned even when the texture wraps.
    lda #0
    sta uu
    sta vv
    ldx #0
    ldy #19
@u:
    lda uu
    lsr
    lsr
    lsr
    lsr
    lsr
    sta tmp
    lda vv
    and #$f0
    ora tmp
    sta map_u+20,x
    eor #$f7
    sta map_u,y
    lda uu
    clc
    adc du
    sta uu
    lda vv
    clc
    adc dv
    sta vv
    txa
    and #1
    beq :+
    jsr sample
:   inx
    dey
    bpl @u
    lda #0
    sta uu
    sta vv
    ldx #0
    ldy #23
@v:
    lda uu
    lsr
    lsr
    lsr
    lsr
    lsr
    sta tmp
    lda vv
    and #$f0
    ora tmp
    sta map_v+24,x
    eor #$f7
    sta map_v,y
    lda uu
    sec
    sbc dv
    sta uu
    lda vv
    clc
    adc du
    sta vv
    txa
    and #1
    beq :+
    jsr sample
:   inx
    dey
    bpl @v
    lda #0
    sta counter
m_row:
    ldx counter
    lda gr_lo,x
    sta dst
    lda gr_hi,x
    clc
    adc page
    sta dst+1
    txa
    asl
    tax
    lda map_v,x
    .repeat 5,I
        sta m_sample+4+I*16
    .endrepeat
    lda map_v+1,x
    .repeat 5,I
        sta m_sample+9+I*16
    .endrepeat
    ldy #39
    jsr sample
m_sample:
    .repeat 5,I
        .assert (*-m_sample) = 16*I, error, "mosaic operand stride"
        ldx map_u,y
        lda texlo,x
        sta tmp
        lda texhi,x
        ora tmp
        sta (dst),y
        .if I < 4
            dey
        .endif
    .endrepeat
    jsr sample
    dey
    bpl m_sample
    inc counter
    lda counter
    cmp #24
    beq :+
    jmp m_row
:   ldx #48
    jsr rest
    jmp lores_show
