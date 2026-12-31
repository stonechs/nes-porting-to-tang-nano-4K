; Reset ROM in the tenth BSRAM. Reads in $8000..$ffff see this ROM.
; Writes in that range go to one half of the 64 KiB USER1 PRG image.
.setcpu "6502"
SPI = $5000
CS = $5001                  ; read selected slot (0 = directory)
BUSY = $5002
FINISH = $5003              ; bit 5 = failed, otherwise C1 mask of flags high byte
BANK = $5004
SLOT = $5005
ptr = $00
lo_crc = $02
hi_crc = $03
slot = $04
flags = $05
.segment "CODE"
reset:
    sei
    cld
    ldx #$ff
    txs
    lda #0
    sta $2000
    sta $2001
    lda CS
    bne selected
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
    beq failed
    cmp #64
    bcc selected
bad_dir:
    jmp failed
selected:
    sta slot
    sta SLOT
    lda #$ff
    sta lo_crc
    sta hi_crc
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
    jsr checked
    sta $2007
    iny
    bne chr_loop
    dec ptr+1
    bne chr_loop
    jsr checked
    cmp #0
    bne failed
    jsr checked
    sta flags
    and #$3e
    bne failed
    jsr checked
    cmp #0
    bne failed
    jsr checked
    cmp #0
    bne failed
    jsr receive
    cmp hi_crc
    bne failed
    jsr receive
    cmp lo_crc
    bne failed
    jsr receive
    eor #$ff
    cmp hi_crc
    bne failed
    jsr receive
    eor #$ff
    cmp lo_crc
    bne failed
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
    jsr begin_read
    lda slot
    jsr exchange
    jsr receive
    jsr receive
    lda #$80
    sta ptr+1
    ldy #0
loop:
    jsr checked
    sta (ptr),y
    iny
    bne loop
    inc ptr+1
    bne loop
    rts
begin_read:
    lda #1
    sta CS
    lda #0
    sta CS
    lda #3
    jmp exchange
checked:
    jsr receive
    pha
    eor hi_crc
    tax
    lda high_table,x
    eor lo_crc
    sta hi_crc
    lda low_table,x
    sta lo_crc
    pla
    rts
receive:
    lda #0
exchange:
    sta SPI
wait_spi:
    bit BUSY
    bmi wait_spi
    lda SPI
    rts

.segment "CRC"
; CCITT table, high and low bytes on separate page boundaries.
.repeat 2, half
    .repeat 256, i
        c .set i << 8
        .repeat 8
            .if c & $8000
                c .set ((c << 1) & $ffff) ^ $1021
            .else
                c .set (c << 1) & $ffff
            .endif
        .endrepeat
        .if half = 0
            .byte >c
        .else
            .byte <c
        .endif
    .endrepeat
.endrepeat
high_table = $fd00
low_table = $fe00
.segment "VECTORS"
    .word halt,reset,halt
