; IV. Project a spinning octahedron. Its six vertices are the positive
; and negative basis vectors, so there is no mesh or frame stream.
; Faces of a convex octahedron are visible when the sum of the vertices'
; camera-space Z coordinates is positive. Each surviving triangle is
; converted to two edge tables and filled with an interlaced colour pair.
vx      = $30                       ; projected vertices 0..5
vy      = $36
vz      = $3c
yaw_s   = $42
yaw_c   = $43
tilt_s  = $44
tilt_c  = $45
roll_s  = $46
roll_c  = $47
cy      = $48
face    = $49
va      = $4a
vb      = $4b
vc      = $4c
end_y   = $4d
scan_y  = $4e
edge_x  = $4f
frac    = $50
istep   = $51
fstep   = $52
dy      = $53
neg     = $54
which   = $55
xleft   = $56
xright  = $57
xbyte   = $58
pattern = $59
scratch = $5b
edgeA   = $0c00
edgeB   = $0d00
xcol    = $0e00
lmask   = $0f00
rmask   = $1000
fills   = $1100
floor0  = $1300
rx      = $5c
ry      = $5d
stripe  = $5e
row2    = $60
spanbit = $62

crystal_init:
    jsr clear_hgr
    ldx #0
    ldy #0
    lda #2
    sta tmp
@maps:
    lda tmp
    sta xcol,x
    lda leftbits,y
    sta lmask,x
    lda rightbits,y
    sta rmask,x
    iny
    cpy #7
    bne :+
    ldy #0
    inc tmp
:   inx
    bne @maps
    ; Four bytes per material: even/odd columns on two adjacent rows.
    ; Expand to 16 strips so that the span writer can index by column.
    ldx #0
    lda #<fills
    sta ptr
    lda #>fills
    sta ptr+1
@strip:
    ldy #0
:   lda inks,x
    sta (ptr),y
    iny
    lda inks+1,x
    sta (ptr),y
    iny
    cpy #24
    bne :-
    lda ptr
    clc
    adc #24
    sta ptr
    bcc :+
    inc ptr+1
:   inx
    inx
    cpx #32
    bne @strip
    jsr firmament
    lda #$20
    sta page
    rts

leftbits:  .byte $ff,$fe,$fc,$f8,$f0,$e0,$c0
rightbits: .byte $81,$83,$87,$8f,$9f,$bf,$ff
inks:
    .byte $55,$2a,$7f,$7f          ; violet frost
    .byte $d5,$aa,$d5,$aa          ; sapphire
    .byte $aa,$d5,$ff,$ff          ; gold
    .byte $55,$2a,$00,$00          ; shadow
    .byte $aa,$d5,$aa,$d5          ; copper
    .byte $d5,$aa,$ff,$ff          ; ice
    .byte $55,$2a,$55,$2a          ; violet
    .byte $d5,$aa,$80,$80          ; deep blue

; Draw static stars into both margins. A low perspective grid fills the
; bottom of the screen. The distance between rays grows with depth.
firmament:
    ldx #0
@stars:
    lda star_y,x
    tay
    lda hgr_lo,y
    sta dst
    lda hgr_hi,y
    sta dst+1
    lda star_ink,x
    ldy star_x,x
    sta (dst),y
    lda dst+1
    clc
    adc #$20
    sta dst+1
    lda star_ink,x
    sta (dst),y
    inx
    cpx #64
    bne @stars
    lda #0
    sta counter
@grid:
    lda counter
    clc
    adc #148
    tax
    lda hgr_lo,x
    sta dst
    sta ptr
    lda hgr_hi,x
    sta dst+1
    clc
    adc #$20
    sta ptr+1
    ldy #39
:   lda #$80
    sta (dst),y
    sta (ptr),y
    dey
    bpl :-
    lda counter
    clc
    adc #6
    sta tmp
    sta scratch
@ray:
    lda #126
    clc
    adc scratch
    tax
    ldy xcol,x
    lda lmask,x
    and rmask,x
    ora (dst),y
    sta (dst),y
    sta (ptr),y
    lda #126
    sec
    sbc scratch
    tax
    ldy xcol,x
    lda lmask,x
    and rmask,x
    ora (dst),y
    sta (dst),y
    sta (ptr),y
    lda scratch
    clc
    adc tmp
    cmp #126
    bcs :+
    sta scratch
    jmp @ray
:   ldx counter
    lda row40lo,x
    sta src
    lda row40hi,x
    sec
    sbc #($40 - (>floor0))
    sta src+1
    ldy #39
:   lda (dst),y
    sta (src),y
    dey
    bpl :-
    inc counter
    lda counter
    cmp #44
    beq :+
    jmp @grid
:
    rts

; Signed multiply. scale accepts a positive magnitude in X.
mul:
    cpx #$80
    bcc @positive
    sta scratch
    txa
    eor #$ff
    clc
    adc #1
    tax
    lda scratch
    jsr scale
    eor #$ff
    clc
    adc #1
    rts
@positive:
    jmp scale

; Rotate the three unit vectors, then use central symmetry to get their
; antipodes. Z remains signed and is only used for the visibility test.
.macro sincos s,c
    tay
    lda sine,y
    eor #$80
    sta s
    tya
    clc
    adc #64
    tay
    lda sine,y
    eor #$80
    sta c
.endmacro

.macro times a0,x0,d0
    lda a0
    ldx x0
    jsr mul
    sta d0
    jsr sample
.endmacro

project:
    lda frame
    asl
    clc
    adc frame
    sincos yaw_s,yaw_c
    lda frame
    asl
    clc
    adc #18
    sincos tilt_s,tilt_c
    lda frame
    clc
    adc #7
    sincos roll_s,roll_c
    ldx frame
    lda sine,x
    lsr
    lsr
    lsr
    lsr
    clc
    lsr
    adc #60                     ; subtract the 8-line top margin
    sta cy
    times yaw_c,#57,vx
    times yaw_s,#57,vx+2
    lda #0
    sta vx+1
    times tilt_c,#57,vy+1
    times tilt_s,#57,vz+1
    times tilt_s,vx+2,vy
    times tilt_c,vx+2,vz
    times tilt_s,vx,vy+2
    times tilt_c,vx,vz+2
    lda #0
    sec
    sbc vz
    sta vz
    lda #0
    sec
    sbc vy+2
    sta vy+2
    lda #2
    sta which
@roll:
    ldy which
    ldx vx,y
    lda roll_c
    jsr mul
    sta rx
    jsr sample
    ldy which
    ldx vy,y
    lda roll_s
    jsr mul
    sta tmp
    lda rx
    sec
    sbc tmp
    sta rx
    jsr sample
    ldy which
    ldx vx,y
    lda roll_s
    jsr mul
    sta ry
    jsr sample
    ldy which
    ldx vy,y
    lda roll_c
    jsr mul
    clc
    adc ry
    sta ry
    jsr sample
    ; Apple II display pixels are slightly taller than they are wide.
    lda rx
    cmp #$80
    ror
    cmp #$80
    ror
    clc
    adc rx
    sta rx
    ldx which
    clc
    adc #126
    sta vx,x
    lda #126
    sec
    sbc rx
    sta vx+3,x
    lda cy
    clc
    adc ry
    lsr
    sta vy,x
    lda cy
    sec
    sbc ry
    lsr
    sta vy+3,x
    lda #0
    sec
    sbc vz,x
    sta vz+3,x
    dec which
    bmi :+
    jmp @roll
:   rts

; A bounded, unrolled clear leaves the stars and floor untouched.
.macro erase page_base
    .local again
    ldx #21
again:
    .repeat 5,J
        lda #0
        .repeat 26,I
            .scope
            yy = 8+J*26+I
            sta page_base+9+(yy & 7)*$400+((yy >> 3)&7)*128+(yy >> 6)*40,x
            .endscope
        .endrepeat
        pad 4
        jsr sample
    .endrepeat
    dex
    bmi :+
    jmp again
:   rts
.endmacro

clear_shape:
    lda page
    beq :+
    jmp clear_second
:   erase $2000
clear_second:
    erase $4000

.macro sort_y vertex1,vertex2
    ldx vertex1
    ldy vertex2
    lda vy,x
    cmp vy,y
    bcc :+
    sty vertex1
    stx vertex2
:
.endmacro

crystal:
    jsr clear_shape
    jsr project
    lda #0
    sta face
@face:
    ldx face
    ldy corners_a,x
    sty va
    lda vz,y
    ldy corners_b,x
    sty vb
    clc
    adc vz,y
    ldy corners_c,x
    sty vc
    clc
    adc vz,y
    bmi @skip
    beq @skip
    jsr triangle
@skip:
    inc face
    lda face
    cmp #8
    bne @face
    jsr grid_motion
    jmp show
corners_a: .byte 0,3,0,3,0,3,0,3
corners_b: .byte 1,1,4,4,1,1,4,4
corners_c: .byte 2,2,2,2,5,5,5,5

triangle:
    sort_y va,vb
    sort_y vb,vc
    sort_y va,vb
    ldx va
    ldy vc
    lda vy,x
    cmp vy,y
    bne :+
    rts
:   sta scan_y
    lda vy,y
    sta end_y
    lda #>edgeA
    sta edge_write+2
    jsr trace
    lda #>edgeB
    sta edge_write+2
    ldx va
    ldy vb
    jsr trace
    ldx vb
    ldy vc
    jsr trace
    ldx face
    lda fill_lo,x
    sta pattern
    clc
    adc #24
    sta stripe
    lda fill_hi,x
    sta pattern+1
    adc #0
    sta stripe+1
; A pair of Apple scanlines shares one set of edge calculations. The
; second line uses its own face colour, preserving the dithered shading.
@line:
    ldx scan_y
    lda edgeA,x
    cmp edgeB,x
    bcc :+
    sta xright
    lda edgeB,x
    sta xleft
    jmp @sorted
:   sta xleft
    lda edgeB,x
    sta xright
@sorted:
    txa
    asl
    clc
    adc #8
    tax
    lda hgr_lo,x
    sta dst
    sta row2
    lda hgr_hi,x
    clc
    adc page
    sta dst+1
    adc #4
    sta row2+1
    ldx xleft
    lda xcol,x
    sta xbyte
    ldx xright
    ldy xcol,x
    lda rmask,x
    cpy xbyte
    beq @narrow
    sta spanbit
    and (pattern),y
    ora (dst),y
    sta (dst),y
    lda spanbit
    and (stripe),y
    ora (row2),y
    sta (row2),y
    jsr sample
@middle:
    dey
    cpy xbyte
    beq @left
    lda (pattern),y
    sta (dst),y
    lda (stripe),y
    sta (row2),y
    jmp @middle
@left:
    lda #$ff
@narrow:
    ldx xleft
    and lmask,x
    sta spanbit
    and (pattern),y
    ora (dst),y
    sta (dst),y
    lda spanbit
    and (stripe),y
    ora (row2),y
    sta (row2),y
    jsr sample
    inc scan_y
    lda scan_y
    cmp end_y
    beq @done
    jmp @line
@done:
    rts
fill_lo:
    .repeat 8,I
        .byte <(fills+I*48-8)
    .endrepeat
fill_hi:
    .repeat 8,I
        .byte >(fills+I*48-8)
    .endrepeat

; Edge interpolation: signed 8.8 slope from a small integer division.
; Use the half-open interval [top,bottom) to share an edge with no cracks.
trace:
    lda vy,y
    sec
    sbc vy,x
    bne :+
    rts
:   sta dy
    lda vy,y
    sta which
    lda dy
    cmp #1
    bne :+
    ldy vy,x
    lda vx,x
    jmp edge_write
:   lda vx,x
    sta edge_x
    lda vx,y
    sec
    sbc edge_x
    sta neg
    bcs :+
    eor #$ff
    adc #1
:   ldy #0
    sty fstep
:   cmp dy
    bcc :+
    sbc dy
    iny
    bne :-
:   sty istep
    ldy #8
:   asl
    cmp dy
    bcc :+
    sbc dy
:   rol fstep
    dey
    bne :--
    bit neg
    bpl :+
    lda #0
    sec
    sbc fstep
    sta fstep
    lda #0
    sbc istep
    sta istep
:   ldy vy,x
    lda #128
    sta frac
    jsr sample
    ldx #4
edge_loop:
    lda edge_x
edge_write:
    sta edgeA,y
    clc
    lda frac
    adc fstep
    sta frac
    lda edge_x
    adc istep
    sta edge_x
    iny
    cpy which
    beq edge_done
    dex
    bne edge_loop
    jsr sample
    ldx #4
    bne edge_loop
edge_done:
    rts

; Moving grid. The page being drawn is two steps behind. Restore only
; its four old lines, then draw the current four, sampling throughout.
grid_motion:
    lda frame
    sec
    sbc #2
    and #15
    sta counter
    jsr grid_pass
    lda frame
    and #15
    clc
    adc #64                     ; bit 6 selects the paint pass
    sta counter
grid_pass:
    lda #4
    sta which
grid_row:
    lda counter
    and #63
    tax
    lda grid_lines,x
    tay
    clc
    adc #148
    tax
    lda hgr_lo,x
    sta dst
    lda hgr_hi,x
    clc
    adc page
    sta dst+1
    lda row40lo,y
    sta src
    lda row40hi,y
    sec
    sbc #($40 - (>floor0))
    sta src+1
    ldy #39
    lda counter
    and #64
    beq :+
    jmp light_grid
:   jsr sample
    .repeat 4
        .repeat 10
            lda (src),y
            sta (dst),y
            dey
        .endrepeat
        pad 6
        jsr sample
    .endrepeat
    jmp next_grid
light_grid:
    jsr sample
    .repeat 4
        lda #$d5
        .repeat 10
            sta (dst),y
            eor #$7f
            dey
        .endrepeat
        pad 34
        jsr sample
    .endrepeat
next_grid:
    lda counter
    clc
    adc #16
    sta counter
    dec which
    beq :+
    jmp grid_row
:   rts
grid_lines:
    .byte 0,0,0,0,0,0,1,1,1,1,1,2,2,2,2,2
    .byte 3,3,3,4,4,4,5,5,5,6,6,7,7,8,8,8
    .byte 9,9,10,10,11,12,12,13,14,14,15,16,17,18,19,20
    .byte 21,22,23,24,25,26,28,29,30,32,33,35,37,39,41,43
