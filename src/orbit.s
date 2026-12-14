; II. Interference curves. 256 sparks follow two changing pairs of
; harmonics. Eight sets of 16-bit addresses decay in a circular queue.
; Erasing old marks costs two indexed loads, regardless of the path.
ox = $0c00
oy = $0d00
ix = $0e00
iy = $1200
harmonic3 = $1400
harmonic5 = $1500
dotbyte = $1000
dotmask = $1100
orbit_init:
    jsr clear_hgr
    ldx #0
    stx phase
    stx angle
@tables:
    lda phase
    clc
    adc #3
    sta phase
    sta harmonic3,x
    lda angle
    sec
    sbc #5
    sta angle
    sta harmonic5,x
    lda sine,x
    lsr
    sta ox,x
    lsr
    sta iy,x
    sta iy+$100,x
    txa
    clc
    adc #64
    tay
    lda sine,y
    lsr
    sta ix,x
    sta ix+$100,x
    lsr
    sta aux
    lsr
    clc
    adc aux
    adc #16
    sta oy,x
    inx
    bne @tables
    ; Build the seven-bit packing map without division.
    ldy #0
    lda #2
    sta tmp
@packing:
    lda tmp
    sta dotbyte,x
    lda bits7,y
    sta dotmask,x
    iny
    cpy #7
    bne :+
    ldy #0
    inc tmp
:   inx
    bne @packing
    ; First eight evictions point into scratch instead of random RAM.
    lda #$1f
:   .repeat 16,I
        sta $4000+I*$100,x
    .endrepeat
    inx
    bne :-
    rts
bits7: .byte 1,2,4,8,16,32,64

orbit:
    lda frame
    and #7
    asl
    ora #$40
    sta oldest+2
    sta save_lo+2
    tax
    inx
    stx oldest+5
    stx save_hi+2
    lda frame
    asl
    sta phase
    sta curve_x+1
    asl
    sta curve_y+1
    clc
    adc phase
    sta spin+1
    lda frame
    asl
    asl
    and #$80
    sta color
    ldx #0
oldest:
    lda $4000,x
    ldy $4100,x
    sta ptr
    sty ptr+1
    ldy #0
    lda #0
    sta (ptr),y
    ldy harmonic3,x
curve_x:
    lda ix,y
    clc
    adc ox,x
    tay
    lda dotmask,y
    ora color
    sta mask
    lda dotbyte,y
    sta dst
    txa
    clc
spin:
    adc #0
    tay
    lda oy,y
    sta tmp
    ldy harmonic5,x
curve_y:
    lda iy,y
    clc
    adc tmp
    tay
    lda hgr_lo,y
    clc
    adc dst
    sta dst
save_lo:
    sta $4000,x
    lda hgr_hi,y
    sta dst+1
save_hi:
    sta $4100,x
    ldy #0
    lda (dst),y
    ora mask
    sta (dst),y
    jsr sample
    inx
    bne oldest
    ldx #32
    jmp rest
