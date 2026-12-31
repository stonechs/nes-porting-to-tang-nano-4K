; Reset ROM in the tenth BSRAM. Reads in $8000..$ffff see this ROM.
; Writes in that range go to one half of the 64 KiB USER1 PRG image.
.setcpu "6502"
SPI = $5000
CS = $5001
BUSY = $5002
FINISH = $5003              ; bit 5 = failed, otherwise C1 mask of flags high byte
BANK = $5004
SLOT = $5005
ptr = $00
slot = $02
flags = $03
.segment "CODE"
reset:
    sei
    cld
    ldx #$ff
    txs
    lda #0
    sta $2000
    sta $2001
    ; Cold reset ignores the old contents of work RAM. On a warm reset
    ; the selector has placed its argument in $02 before entering this ROM.
    bit FINISH
    bmi warm
    jmp menu
warm:
    lda slot
    cmp #64
    bne :+
    jmp menu
:   bcs failed
    cmp #0
    bne selected
    jsr read_default
    beq failed
selected:
    sta slot
    sta SLOT
    jsr header
    bcs failed
    lda #0
    sta ptr
    jsr copy_prg
    lda #1
    jsr copy_prg
    ; Stay selected. The CHR image immediately follows the second PRG read.
    bit $2002
    sty $2006                 ; Y is zero
    sty $2006
    lda #32
    sta ptr+1
chr_loop:
    jsr receive
    sta $2007
    iny
    bne chr_loop
    dec ptr+1
    bne chr_loop
    lda flags
    jmp done
failed:
    lda #$20
done:
    sta FINISH
halt:
    jmp halt

copy_prg:
    sta BANK
    lda #1                  ; skip the 256-byte slot header
    jsr slot_read
    lda #$80
    sta ptr+1
    ldy #0
loop:
    jsr receive
    sta (ptr),y
    iny
    bne loop
    inc ptr+1
    bne loop
    rts
; All entry paths validate N4K1 and flags before copying any payload.
; Carry clear on success, flags holds the Mapper 0 configuration byte.
header:
    lda #0
    ldx #$80
    jsr slot_offset
    ldx #0
:   jsr receive
    cmp signature,x
    bne bad_header
    inx
    cpx #4
    bne :-
    jsr receive
    bne bad_header
    jsr receive
    sta flags
    and #$3e
    bne bad_header
    jsr receive
    bne bad_header
    jsr receive
    bne bad_header
    clc
    rts
bad_header:
    sec
    rts
signature: .byte "N4K1"

; Start a read in the current slot at page A, with optional byte offset X.
slot_read:
    ldx #0
slot_offset:
    pha
    jsr begin_read
    lda slot
    jsr exchange
    pla
    jsr exchange
    txa
    jmp exchange
begin_read:
    lda #3
command:
    pha
    jsr deselect
    lda #0
    sta CS
    pla
    jmp exchange
receive:
    lda #0
exchange:
    sta SPI
wait_spi:
    bit BUSY
    bmi wait_spi
    lda SPI
    rts

read_default:
    jsr begin_read
    lda #0
    jsr exchange
    lda #$f0
    jsr exchange
    jsr receive
    jsr receive
    cmp #'N'
    bne bad_dir
    jsr receive
    cmp #'4'
    bne bad_dir
    jsr receive
    cmp #'K'
    bne bad_dir
    jsr receive
    cmp #64
    bcs bad_dir
    cmp #0
    rts
bad_dir:
    lda #0
    rts

.include "menu.inc"

.segment "VECTORS"
    .word halt,reset,halt
