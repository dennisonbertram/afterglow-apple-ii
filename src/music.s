; Two 16-bit phase accumulators drive a single output bit. A stationary
; high oscillator lets its partner through. No IRQ, timer, or sound card.
; Including JSR, each path through sample takes 72 cycles, preserving X, Y.
; In the steady drawing loops the other 136 cycles are for graphics.

.macro pad cycles
    .local remain
    .assert (cycles) >= 0, error, "negative padding"
    .repeat (cycles)/48
        jsr delay48
    .endrepeat
    remain = (cycles) .mod 48
    .if remain >= 24
        jsr delay24
    .endif
    .if (remain .mod 24) >= 12
        jsr delay12
    .endif
    .if (remain .mod 12) = 1
        .error "one-cycle remainder"
    .elseif (remain .mod 2) = 1
        bit $00
        .repeat ((remain .mod 12)-3)/2
            nop
        .endrepeat
    .else
        .repeat (remain .mod 12)/2
            nop
        .endrepeat
    .endif
.endmacro

delay48:
    jsr delay24
    jsr delay12
    rts
delay24:
    jsr delay12
delay12:
    rts

.align 64
sample:
    clc
    lda lead_phase
    adc lead_step
    sta lead_phase
    lda lead_phase+1
    adc lead_step+1
    sta lead_phase+1
    clc
    lda bass_phase
    adc bass_step
    sta bass_phase
    lda bass_phase+1
    adc bass_step+1
    sta bass_phase+1
    and lead_phase+1
    eor level
    bpl sustain
speaker:
    bit $c030
    lda level
    eor #$80
    sta level
    rts
sustain:
    bit $00
    nop
    nop
    nop
    nop
    rts

; X more samples to the next video frame.
rest:
    jsr sample
    pad 131
    dex
    bne rest
    rts

score:
    ldx scene
    lda score_lo,x
    sta tune
    lda score_hi,x
    sta tune+1
    lda frame
    lsr
    and #63
    tay
    lda (tune),y
    tax
    bne :+
    lda #$80
    sta lead_phase+1
:   lda note_lo,x
    sta lead_step
    lda note_hi,x
    sta lead_step+1
    tya
    ora #64
    tay
    lda (tune),y
    tax
    bne :+
    lda #$80
    sta bass_phase+1
:   lda note_lo,x
    sta bass_step
    lda note_hi,x
    sta bass_step+1
    rts
