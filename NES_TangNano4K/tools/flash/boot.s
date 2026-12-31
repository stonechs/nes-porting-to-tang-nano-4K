; Reset ROM in the tenth BSRAM. Reads in $8000..$ffff see this ROM.
; Writes in that range go to one 32 KiB window of the 256 KiB PRG area.
.setcpu "6502"
SPI = $5000
CS = $5001
BUSY = $5002
FINISH = $5003              ; bit 5 = failed, bits 4:3 mapper, 2:0 size, 7:6 CHR/NT
BANK = $5004
SLOT = $5005
ptr = $00
slot = $02
part = $03
; Continuation headers are compared with these four consecutive bytes.
owner = $0f
seq = $10
mapper = $11
flags = $12
span = $13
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
    sta part
copy_next:
    jsr copy_prg
    inc part
    lda part
    cmp span
    bcs copy_chr
    inc slot
    bne copy_next
copy_chr:
    cmp #1
    bne :+
    jsr copy_prg             ; mirror 32 KiB into the upper USER1 half
:   ; CHR follows the last 32 KiB page.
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
    lda mapper
    asl
    asl
    asl
    ora flags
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
 ; Validate the entire chain before listing, launching or erasing the head.
header:
    lda slot
    sta owner
    jsr signature_read
    bcs bad_header
    cmp #'1'
    bne bad_header
    jsr receive
    sta mapper
    cmp #3
    bcs bad_header
    jsr receive
    sta flags
    and #$38
    bne bad_header
    jsr receive
    bne bad_header
    jsr receive
    bne bad_header
    lda flags
    and #7
    tax
    lda mapper
    bne banked
    cpx #2
    bcs bad_header
    bcc size_ok
banked:
    bit flags
    bpl bad_header           ; banked titles require CHR RAM
    dex
    cpx #4
    bcs bad_header
    inx
size_ok:
    lda sizes,x
    sta span
    ldx #0
    stx seq
next_part:
    inc seq
    lda seq
    cmp span
    beq valid
    inc slot
    lda slot
    cmp #64
    bcs bad_header
    jsr signature_read
    bcs bad_header
    cmp #'C'
    bne bad_header
    ldx #0
:   jsr receive
    cmp owner,x
    bne bad_header
    inx
    cpx #4
    bne :-
    beq next_part
valid:
    clc
    bcc restore
bad_header:
    sec
restore:
    lda owner
    sta slot
    rts
sizes: .byte 1,1,2,4,8
signature_read:
    lda #0
    ldx #$80
    jsr slot_offset
    ldx #0
:   jsr receive
    cmp signature,x
    bne mismatch
    inx
    cpx #3
    bne :-
    jsr receive
    clc
    rts
mismatch:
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
