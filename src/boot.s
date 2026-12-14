; AFTERGLOW single-sector Disk II loader.
; Slot 6 ROM $C65C reads one sector, increments $26/$27 and $3D, then
; jumps back to $0801 when the byte at $0800 is 1.  Patch the entry JMP
; after first entry so that each ROM reentry resumes the load loop.

.setcpu "6502"

.segment "BOOT"

        .byte   1                       ; ROM sector limit: one sector per call
entry:  jmp     initialize              ; starts at $0801; patched to resume

initialize:
        bit     $C051                   ; 40-column text
        bit     $C054                   ; text page 1
        bit     $C052                   ; full screen
        ldx     #$00
        lda     #$A0                    ; clear the entire text page
@clear:
        sta     $0400,x
        sta     $0500,x
        sta     $0600,x
        sta     $0700,x
        inx
        bne     @clear
        ldx     #$00
@title:
        lda     title,x
        sta     $05B7,x                 ; row 11, column 15
        inx
        cpx     #$09
        bne     @title
        ldx     #$00
@loading:
        lda     loading,x
        sta     $0635,x
        inx
        cpx     #$07
        bne     @loading

        lda     #<resume
        sta     entry+1
        lda     #>resume
        sta     entry+2

        lda     #$60                    ; slot 6 base used by Disk II ROM
        sta     $2B                     ; ROM restores X from this on reentry
        lda     #$00
        sta     $26                     ; destination $6000
        sta     read_index
        sta     phase
        lda     #$60
        sta     $27
        lda     #$01
        sta     $41                     ; first payload track
        jsr     step_one_track          ; boot ROM left the head on track 0

resume:
        lda     read_index              ; next page in the interleave schedule
        cmp     #$10
        bcc     read_sector

        lda     $41
        cmp     #$06
        beq     finished                ; tracks 1..6 are exactly 96 pages

        jsr     step_one_track          ; two half-track steps with delays
        inc     $41
        lda     #$00
        sta     read_index
        lda     $41
        sec
        sbc     #$02
        clc
        adc     #$08                    ; dots after LOADING
        tax
        lda     #$AE
        sta     $0635,x                 ; one progress dot per completed track

read_sector:
        ldx     read_index
        lda     sector_order,x
        sta     $3D                     ; physical sector requested from ROM
        inc     read_index
        lda     #$00
        ldx     #$60
        ldy     #$00
        jmp     $C65C                   ; returns via JMP $0801, not RTS

finished:
        lda     #$00
        ldx     #$60
        sta     $C088,x                 ; slot 6 motor off
        jmp     $6000

; The ROM bootstrap homes the head to track 0 with phase 0 energized.
; Advance through phases 1, 2, 3, 0, two half-track steps per track.
step_one_track:
        lda     #$02
        sta     step_count
@step:
        inc     phase
        lda     phase
        and     #$03
        sta     phase
        asl     a
        clc
        adc     #$60
        tax
        lda     $C081,x                 ; energize the next phase coil
        lda     phase
        sec
        sbc     #$01
        and     #$03
        asl     a
        clc
        adc     #$60
        tax
        lda     $C080,x                 ; release previous coil before settling
        lda     #$56
        jsr     $FCA8                   ; Disk II stepper settling delay
        dec     step_count
        bne     @step
        rts

title:  .byte   $C1,$C6,$D4,$C5,$D2,$C7,$CC,$CF,$D7 ; AFTERGLOW
loading:.byte   $CC,$CF,$C1,$C4,$C9,$CE,$C7          ; LOADING
sector_order: .byte 0,2,4,6,8,10,12,14,1,3,5,7,9,11,13,15

phase:      .res 1
step_count: .res 1
read_index: .res 1
