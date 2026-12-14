; VI. Twisting foil and a sine scroller. Page 2 becomes executable RAM.
; Rather than calculate 34 interleaved HGR addresses per column per frame,
; write a specialised procedure for each of the 32 possible elevations.
echo_init:
    jsr clear_hgr
    ldx #0
@stars:
    ldy star_y,x
    cpy #118
    bcs @skip
    lda hgr_lo,y
    sta dst
    lda hgr_hi,y
    sta dst+1
    lda star_x,x
    cmp #6
    bcc @ok
    cmp #34
    bcc @skip
@ok:
    tay
    lda star_ink,x
    sta (dst),y
@skip:
    inx
    cpx #64
    bne @stars
    lda #0
    sta ptr
    lda #$40
    sta ptr+1
@routine:
    lda ptr+1
    clc
    adc #127-$40
    tax
    ldy #0
    jsr blank_three
    lda #>letters0
    sta tmp
@glyph:
    lda #$bd                    ; LDA lettersN,X
    jsr emit
    lda #0
    jsr emit
    lda tmp
    jsr emit
    jsr store_row
    jsr store_row
    jsr store_row
    jsr store_row
    inc tmp
    lda tmp
    cmp #>letters3
    bne @continue
    lda #$20                    ; JSR sample
    jsr emit
    lda #<sample
    jsr emit
    lda #>sample
    jsr emit
@continue:
    lda tmp
    cmp #(>letters6)+1
    bne @glyph
    jsr blank_three
    lda #$60                    ; RTS
    jsr emit
    inc ptr+1
    lda ptr+1
    cmp #$60
    bne @routine
    rts
blank_three:
    lda #$a9                    ; LDA #0
    jsr emit
    lda #0
    jsr emit
    jsr store_row
    jsr store_row
store_row:
    lda #$99                    ; STA screen_address,Y
    jsr emit
    lda hgr_lo,x
    jsr emit
    lda hgr_hi,x
    inx
emit:
    sta (ptr),y
    iny
    rts

echo:
    lda frame
    asl
    sta phase
    clc
    adc frame
    sta angle
    lda #0
    sta counter
foil_row:
    ldx counter
    lda hgr_lo,x
    clc
    adc #6
    sta dst
    sta link
    lda hgr_hi,x
    sta dst+1
    clc
    adc #4
    sta link+1
    txa
    lsr
    sta tmp
    txa
    asl
    clc
    adc angle
    tay
    lda sine,y
    lsr
    lsr
    lsr
    clc
    adc phase
    clc
    adc tmp
    and #127
    tax
    ldy #0
    pad 32
    jsr sample
    .repeat 4,J
        .repeat 7,I
            lda foil0+(J*7+I)*128,x
            sta (dst),y
            sta (link),y
            iny
        .endrepeat
        pad 10
        jsr sample
    .endrepeat
    inc counter
    inc counter
    lda counter
    cmp #120
    beq marquee
    jmp foil_row
marquee:
    lda frame
    asl
    asl
    sta phase
    ldy #0
column:
    lda phase
    clc
    adc #5
    sta phase
    tax
    lda sine,x
    lsr
    lsr
    lsr
    ora #$40
    sta render_column+2
    tya
    clc
    adc frame
    tax
render_column:
    jsr $4000
    pad 12
    jsr sample
    iny
    cpy #40
    bne column
    rts
