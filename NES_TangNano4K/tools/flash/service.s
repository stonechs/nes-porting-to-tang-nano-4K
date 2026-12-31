; 6502 service NROM. The host writes this 1 KiB image to PRG $7C00
; (CPU $FC00) and a <=16 KiB data chunk at PRG $0000 (CPU $8000).
; Never linked into a cartridge. Flash commands are issued by this CPU.
.setcpu "6502"
SPI = $5000
CS  = $5001
BUSY = $5002
FINISH = $5003
reply = $05
JOB = $fb00
SLOT = JOB+1
PAGE = JOB+2
COUNT = JOB+3
ptr = $00
page = $02
retry = $03
.segment "CODE"
reset:
    sei
    cld
    ldx #$ff
    txs
    lda #0
    sta $2000
    sta $2001
    sta ptr
    lda #$80
    sta ptr+1
    lda PAGE
    sta page
    lda #$9f
    jsr command
    ldx #3
idloop:
    jsr read
    sta reply-1,x           ; JEDEC in little-endian order
    dex
    bne idloop
    jsr release
    lda JOB
    beq success
    lda SLOT
    cmp #64
    bcs invalid
    ldx COUNT
    beq invalid
    cpx #65
    bcs invalid
    txa
    sec
    sbc #1
    clc
    adc PAGE
    bcs invalid
    lda JOB
    cmp #1
    beq scan
    cmp #4
    beq scan
    cmp #2
    beq program
    cmp #3
    bne invalid
    cpx #16
    bne invalid
    lda PAGE
    and #15
    bne invalid
    jsr enable
    lda #$20
    jsr addressed
    jsr finish
    jmp scan
invalid:
    lda #$e1
    bne exit
success:
    lda #$80
exit:
    ; Send the four-byte reply through the normal CHR RAM port. Publish
    ; completion only after the last PPUDATA write has drained.
    pha
    bit $2002
    lda #0
    sta $2006
    sta $2006
    pla
    sta $2007
    lda reply
    sta $2007
    lda reply+1
    sta $2007
    lda reply+2
    sta $2007
    lda #$80
    sta FINISH
halt:
    jmp halt

program:
    jsr enable
    lda #$02
    jsr addressed
    ldy #0
send:
    lda (ptr),y
    jsr exchange
    iny
    bne send
    jsr finish
    jsr next
    bne program
    lda PAGE
    sta page
    lda #$80
    sta ptr+1
    ldx COUNT
scan:
    lda #$03
    jsr addressed
    ldy #0
check:
    jsr read
    pha
    lda JOB
    and #1
    beq compare
    pla
    cmp #$ff
    bne mismatch
    jmp advance
compare:
    pla
    cmp (ptr),y
    beq advance
    ; VERIFY accepts legacy slots with any old checksum at $A004..$A007.
    ; PROGRAM readback still compares every byte, including page padding.
    lda JOB
    cmp #4
    bne mismatch
    lda SLOT
    beq mismatch
    lda page
    cmp #$a0
    bne mismatch
    tya
    and #$fc
    cmp #4
    bne mismatch
advance:
    iny
    bne check
    jsr next
    bne check
    jsr release
    jmp success
mismatch:
    jsr release
    lda page
    sta reply+1
    sty reply
    lda #$e2
    jmp exit
next:
    inc page
    inc ptr+1
    dex
    rts

enable:
    lda #$06
    jsr command
    jsr release
    jsr status
    and #3
    cmp #2
    beq enabled
    lda #$e3
    jmp exit
enabled:
    rts
finish:
    jsr release
    lda #0
    sta retry
    sta retry+1
poll:
    jsr status
    and #1
    beq ready
    inc retry
    bne poll
    inc retry+1
    bne poll
    lda #$e4
    jmp exit
ready:
    rts
status:
    lda #$05
    jsr command
    jsr read
    pha
    jsr release
    pla
    rts
addressed:
    jsr command
    lda SLOT
    jsr exchange
    lda page
    jsr exchange
read:
    lda #0
    jmp exchange
command:
    pha
    lda #0
    sta CS
    pla
exchange:
    sta SPI
wait_spi:
    bit BUSY
    bmi wait_spi
    lda SPI
    rts
release:
    lda #1
    sta CS
    rts
.segment "VECTORS"
    .word halt,reset,halt
