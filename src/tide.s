; I. The first page is the display. The second contains the original
; 192 raster lines in straight order, ready to be sampled by the waves.
tide_init:
    jsr black
    bit PAGE1
    bit LORES
    lda #<plate
    sta fetch+1
    lda #>plate
    sta fetch+2
    lda #0
    sta dst
    lda #$40
    sta dst+1
unpack:
    jsr fetch
    cmp #0                      ; fetch advances a self-modifying operand
    beq unpacked
    ldy #0
    tax
    bmi reference
literal:
    jsr fetch
    sta (dst),y
    iny
    dex
    bne literal
    beq bump
reference:
    and #$7f
    clc
    adc #3
    tax
    jsr fetch
    sta link
    jsr fetch
    sta link+1
:   lda (link),y
    sta (dst),y
    iny
    dex
    bne :-
bump:
    tya
    clc
    adc dst
    sta dst
    bcc unpack
    inc dst+1
    bcs unpack
fetch:
    lda $ffff
    inc fetch+1
    bne :+
    inc fetch+2
:   rts
unpacked:
    ldx #0
:   lda row40lo,x
    sta src
    lda row40hi,x
    sta src+1
    lda hgr_lo,x
    sta dst
    lda hgr_hi,x
    sta dst+1
    ldy #39
:   lda (src),y
    sta (dst),y
    dey
    bpl :-
    inx
    cpx #192
    bne :--
    bit HIRES
    rts

tide:
    lda frame
    asl
    asl
    asl
    sta phase
    ldx #136
wave:
    ; A travelling wave refracts the source by up to two lines.
    lda hgr_lo,x
    sta dst
    lda hgr_hi,x
    sta dst+1
    lda phase
    clc
    adc #19
    sta phase
    tay
    lda sine,y
    lsr
    lsr
    lsr
    lsr
    lsr
    lsr
    sta tmp
    txa
    sec
    sbc #2
    clc
    adc tmp
    cmp #192
    bcc :+
    lda #191
:   tay
    lda row40lo,y
    sta src
    lda row40hi,y
    sta src+1
    ldy #0
    pad 46
    jsr sample
    .repeat 4
        .repeat 10
            lda (src),y
            sta (dst),y
            iny
        .endrepeat
        pad 6
        jsr sample
    .endrepeat
    inx
    cpx #192
    beq glint
    jmp wave

; Sweep a narrow highlight over the chrome lower half of the logo.
; Restore the previous column from the unpacked plate, even over counters.
glint:
    lda frame
    and #63
    tax
    ldy #0
    cpx #40
    bcc :+
    jmp no_shine
:
    .repeat 16,I
        .scope
        yy = 41+I
        line = $2000+((yy & 7)*$400)+(((yy >> 3)&7)*128)+(yy >> 6)*40
        lda $4000+40*yy,x
        sta line,x
        cpx #39
        beq :+
        lda $4000+40*yy+1,x
        asl
        ora $4000+40*yy+1,x
        and #$7f
        sta line+1,x
:       .endscope
        .if (I .mod 4) = 3
            pad 16
            jsr sample
        .endif
    .endrepeat
    jmp beacon
no_shine:
    ldx #4
    jsr rest
beacon:
    lda frame
    and #15
    tax
    lda flashes,x
    sta $2000+6+($400*6)+($80*2)+40      ; row 86
    txa
    eor #7
    tax
    lda flashes,x
    sta $2000+33+($400*6)+($80*3)+40     ; row 94
    ldx #4
    jmp rest
flashes:
    .byte $8a,$9c,$ff,$9c,$8a,$88,$80,$80,$80,$80,$80,$80,$80,$80,$80,$80
