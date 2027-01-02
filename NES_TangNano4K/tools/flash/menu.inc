count = $04
cursor = $05
preferred = $06
lastpad = $07
pad = $08
row = $09
index = $0a
line = $0b
slots = $0300
VRAM = $2007
ADDR = $2006
MASK = $2001
STATUS = $2002
PAD1 = $4016

; Cold boot and PC menu request. Validate every slot independently, so
; gaps and a missing/stale default record cannot hide installed games.
menu:
    jsr read_default
    sta preferred
    lda #0
    sta cursor
    sta count
    lda #1
    sta slot
scan:
    jsr header
    bcs skip
    ldx count
    lda slot
    sta slots,x
    cmp preferred
    bne :+
    stx cursor
:   inc count
skip:
    inc slot
    lda slot
    cmp #64
    bne scan
    jsr deselect
    jsr graphics
    jsr draw_page
    jsr keys                 ; held game buttons are not new menu presses
    sta lastpad
    lda #$80
    sta SLOT                 ; menu waiting, safe for PC takeover
poll:
    jsr keys
    lda lastpad
    eor #$ff
    and pad
    ldx pad
    stx lastpad
    ldy count
    beq poll
    cpx #3                   ; A+B together, with at least one new edge
    bne :+
    and #3
    beq poll
    jmp ask_delete
:   tax
    and #8                   ; Start
    bne launch
    txa
    and #$30
    beq poll
    cmp #$30
    beq poll
    ldx cursor
    cmp #$10
    beq up
    inx
    cpx count
    bcc moved
    ldx #0
    beq moved
up:
    cpx #0
    bne :+
    ldx count
:   dex
moved:
    txa
    eor cursor
    and #$f8
    beq same_page
    stx cursor
    jsr draw_page
    jmp poll
same_page:
    lda #0
    jsr arrow
    stx cursor
    lda #2
    jsr arrow
    jsr scroll
    jmp poll
launch:
    lda #0
    sta MASK
    ldx cursor
    lda slots,x
    jmp selected

keys:
    jsr vblank
    lda #1
    sta PAD1
    lda #0
    sta PAD1
    ldx #8
:   lda PAD1
    lsr
    ror pad
    dex
    bne :-
    lda pad
    rts

vblank:
    bit STATUS
    bpl vblank
    rts
scroll:
    lda #0
    sta $2000
    sta $2005
    sta $2005
    rts

; Draw eight rows, with a two-tile pitch. Rendering stays disabled
; while SPI is in use. Same-page movement only changes two tiles.
draw_page:
    lda #0
    sta MASK
    bit STATUS
    lda #$20
    sta ADDR
    lda #0
    sta ADDR
    ldy #0
    ldx #4
:   sta VRAM
    iny
    bne :-
    dex
    bne :-
    lda #$20
    sta ADDR
    lda #$64
    sta ADDR
    ldx #0
    jsr text
    lda count
    jsr decimal
    lda #$a3
    jsr rule
    lda #$e3
    jsr rule_end
    jsr show_help
    lda count
    bne has_games
    lda #$21
    sta ADDR
    lda #$c9
    sta ADDR
    ldx #empty-labels
    jsr text
    jmp show
has_games:
    lda cursor
    and #$f8
    sta index
    lda #0
    sta row
draw_row:
    lda row
    jsr locate
    lda #0
    sta VRAM
    sta VRAM
    ldx index
    lda slots,x
    sta slot
    jsr decimal
    lda #0
    sta VRAM
    sta VRAM
    jsr title
    jsr deselect
    inc index
    lda index
    cmp count
    beq rows_done
    inc row
    lda row
    cmp #8
    bne draw_row
rows_done:
    lda #2
    jsr arrow
show:
    jsr vblank
    jsr scroll
    lda #$0a
    sta MASK
    rts

; NT $20e4 + 64*row (rows 7,9,...,21). Preserve X for cursor changes.
arrow:
    pha
    lda cursor
    and #7
    jsr locate
    pla
    sta VRAM
    rts
locate:
    clc
    adc #3
    sta line
    lsr
    lsr
    clc
    adc #$20
    sta ADDR
    lda line
    ror
    ror
    ror
    and #$c0
    ora #$24
    sta ADDR
    rts
rule:
    ldx #$20
    bne bar
rule_end:
    ldx #$22
bar:
    stx ADDR
    sta ADDR
    ldx #26
    lda #1
:   sta VRAM
    dex
    bne :-
    rts
decimal:
    ldx #'0'
:   cmp #10
    bcc :+
    sbc #10
    inx
    bne :-
:   stx VRAM
    ora #'0'
    sta VRAM
    rts
footer:
    lda #$23
    sta ADDR
    lda #$24
    sta ADDR
    rts
show_help:
    jsr footer
    ldx #help-labels
text:
    lda labels,x
    beq text_done
    sta VRAM
    inx
    bne text
text_done:
    rts

; File name at slot offset 0. Render up to 18 tiles, folding lowercase.
; Skip UTF-8 continuation bytes so unsupported characters occupy one tile.
title:
    lda #0
    jsr slot_read
    ldx #18
    ldy #128
next_char:
    jsr receive
    beq title_done
    cmp #$80
    bcc ascii
    cmp #$c0
    bcc continuation
    bcs unknown
ascii:
    cmp #'_'
    bne :+
    lda #3
    bne emit
:   cmp #'a'
    bcc printable
    cmp #'z'+1
    bcs unknown
    and #$df
printable:
    cmp #' '
    bcc unknown
    cmp #'Z'+1
    bcc emit
unknown:
    lda #'?'
emit:
    sta VRAM
    dex
    beq title_done
continuation:
    dey
    bne next_char
title_done:
    rts

; Release the A+B chord, then confirm with a separate A press and release.
; Another chord (including a reset attempt) cannot confirm a deletion.
target = $0c
sector = $0d
fallback = $0e
ask_delete:
    ldx cursor
    lda slots,x
    sta target
    jsr footer
    ldx #question-labels
    jsr text
    lda target
    jsr decimal
    ldx #choices-labels
    jsr text
    jsr scroll
release_keys:
    jsr keys
    bne release_keys
    jsr keys
    bne release_keys
confirm:
    jsr keys
    beq confirm
    cmp #1
    bne cancel_delete
confirm_a:
    jsr keys
    beq delete_slot
    cmp #1
    beq confirm_a
cancel_delete:
    sta lastpad
    jsr show_help
    jsr scroll
    jmp poll

delete_slot:
    ; Block loader takeover while erasing, exactly as for the game copy.
    lda target
    sta SLOT
    sta slot
    beq fault
    cmp #64
    bcs fault
    jsr header
    bcs fault
    lda #$9f
    jsr command
    jsr receive
    cmp #$85
    bne fault
    jsr receive
    cmp #$60
    bne fault
    jsr receive
    cmp #$16
    bne fault
erase_part:
    lda #0
erase_next:
    sta sector
    jsr erase_sector
    lda sector
    clc
    adc #16
    cmp #$b0
    bcc erase_next
    inc slot
    dec span
    bne erase_part
    lda target
    cmp preferred
    beq new_default
finished:
    jmp menu
fault:
    ; Unwind any nested SPI helpers. Re-scan after acknowledging the error.
    ldx #$ff
    txs
    jsr deselect
    jsr vblank
    jsr footer
    ldx #error_msg-labels
    jsr text
    jsr scroll
    lda #$80
    sta SLOT
:   jsr keys
    bne :-
:   jsr keys
    beq :-
    jmp menu

new_default:
    lda #0
    sta slot
    lda #$f0
    sta sector
    jsr erase_sector
    lda count
    cmp #2
    bcc finished
    lda slots
    cmp target
    bne :+
    lda slots+1
:   sta fallback
    lda #2
    jsr modify
    ldx #0
:   lda signature,x
    jsr exchange
    inx
    cpx #3
    bne :-
    lda fallback
    jsr exchange
    jsr ready
    jsr read_default
    cmp fallback
    bne fault
    jmp menu

; Each sector is erased, polled to completion and checked byte by byte.
erase_sector:
    lda #$20
    jsr modify
    jsr ready
    lda sector
    jsr slot_read
    ldx #16
    ldy #0
:   jsr receive
    cmp #$ff
    bne io_error
    iny
    bne :-
    dex
    bne :-
    jmp deselect
io_error:
    jmp fault
modify:
    pha
    lda #6
    jsr command
    jsr read_status
    and #3
    cmp #2
    bne io_error
    pla
    jsr command
    lda slot
    jsr exchange
    lda sector
    jsr exchange
    jmp receive
ready:
    ldx #0
    ldy #0
:   jsr read_status
    lsr
    bcc idle
    iny
    bne :-
    inx
    bne :-
    beq io_error
idle:
    rts
read_status:
    lda #5
    jsr command
    jsr receive
    pha
    jsr deselect
    pla
    rts

labels: .byte "NES   GAME SELECT     ",0
help:   .byte "UP/DN START PLAY A+B DEL",0
question: .byte "DELETE ",0
choices: .byte "? A YES  B NO  ",0
error_msg: .byte "DELETE FAILED  PRESS KEY",0
empty:  .byte "NO GAMES FOUND",0
deselect:
    lda #1
    sta CS
    rts

; Install a 5x7 font in writable CHR. ASCII tile numbers let the CPU
; stream names straight from SPI. Tile 0 is blank, 1 rule, 2 pointer.
graphics:
    bit STATUS
    lda #$3f
    sta ADDR
    lda #0
    sta ADDR
    ldx #0
:   lda palette,x
    sta VRAM
    inx
    cpx #4
    bne :-
    lda #0
    sta ADDR
    sta ADDR
    ldx #0
:   lda shapes,x
    sta VRAM
    inx
    cpx #64
    bne :-
    lda #2
    sta ADDR
    lda #0
    sta ADDR
    lda #<glyphs
    sta ptr
    lda #>glyphs
    sta ptr+1
    ldx #59
glyph:
    ldy #0
:   lda (ptr),y
    sta VRAM
    iny
    cpy #7
    bne :-
    lda #0
    ldy #9
:   sta VRAM
    dey
    bne :-
    clc
    lda ptr
    adc #7
    sta ptr
    bcc :+
    inc ptr+1
:   dex
    bne glyph
    rts
palette: .byte $01,$30,$2c,$28
shapes:
    .res 16,0
    .res 8,0
    .byte 0,0,0,$ff,$ff,0,0,0
    .repeat 2
    .byte $40,$60,$70,$78,$70,$60,$40,0
    .endrepeat
    .byte 0,0,0,0,0,0,0,$7c
    .res 8,0
glyphs:
    .byte $00,$00,$00,$00,$00,$00,$00  ; space
    .byte $10,$10,$10,$10,$10,$00,$10  ; !
    .byte $28,$28,$00,$00,$00,$00,$00  ; "
    .byte $28,$7c,$28,$7c,$28,$00,$00  ; #
    .byte $10,$3c,$10,$14,$38,$10,$00  ; $
    .byte $00,$04,$04,$10,$10,$20,$00  ; %
    .byte $18,$28,$10,$28,$28,$14,$00  ; &
    .byte $10,$10,$00,$00,$00,$00,$00  ; '
    .byte $08,$10,$10,$10,$10,$10,$08  ; (
    .byte $20,$10,$10,$10,$10,$10,$20  ; )
    .byte $00,$04,$14,$00,$28,$04,$14  ; *
    .byte $00,$00,$10,$7c,$10,$00,$00  ; +
    .byte $00,$00,$00,$00,$00,$10,$20  ; ,
    .byte $00,$00,$00,$7c,$00,$00,$00  ; -
    .byte $00,$00,$00,$00,$00,$00,$10  ; .
    .byte $04,$04,$08,$10,$10,$20,$20  ; /
    .byte $38,$44,$4c,$54,$64,$44,$38  ; 0
    .byte $10,$30,$10,$10,$10,$10,$38  ; 1
    .byte $38,$44,$04,$08,$10,$20,$7c  ; 2
    .byte $78,$04,$04,$08,$04,$04,$78  ; 3
    .byte $08,$18,$28,$48,$7c,$08,$08  ; 4
    .byte $7c,$40,$40,$78,$04,$04,$78  ; 5
    .byte $18,$20,$40,$78,$44,$44,$38  ; 6
    .byte $7c,$04,$08,$10,$20,$20,$20  ; 7
    .byte $38,$44,$44,$38,$44,$44,$38  ; 8
    .byte $38,$44,$44,$3c,$04,$08,$30  ; 9
    .byte $00,$00,$10,$00,$00,$10,$00  ; :
    .byte $00,$00,$10,$00,$00,$10,$20  ; ;
    .byte $08,$10,$20,$40,$20,$10,$08  ; <
    .byte $00,$00,$7c,$00,$7c,$00,$00  ; =
    .byte $40,$20,$10,$08,$10,$20,$40  ; >
    .byte $38,$44,$44,$08,$10,$00,$10  ; ?
    .byte $38,$44,$54,$5c,$40,$40,$3c  ; @
    .byte $38,$44,$44,$7c,$44,$44,$44  ; A
    .byte $78,$44,$44,$78,$44,$44,$78  ; B
    .byte $3c,$40,$40,$40,$40,$40,$3c  ; C
    .byte $78,$44,$44,$44,$44,$44,$78  ; D
    .byte $7c,$40,$40,$78,$40,$40,$7c  ; E
    .byte $7c,$40,$40,$78,$40,$40,$40  ; F
    .byte $3c,$40,$40,$5c,$44,$44,$3c  ; G
    .byte $44,$44,$44,$7c,$44,$44,$44  ; H
    .byte $38,$10,$10,$10,$10,$10,$38  ; I
    .byte $1c,$04,$04,$04,$04,$44,$38  ; J
    .byte $44,$48,$50,$60,$50,$48,$44  ; K
    .byte $40,$40,$40,$40,$40,$40,$7c  ; L
    .byte $44,$6c,$54,$54,$44,$44,$44  ; M
    .byte $44,$64,$54,$4c,$44,$44,$44  ; N
    .byte $38,$44,$44,$44,$44,$44,$38  ; O
    .byte $78,$44,$44,$78,$40,$40,$40  ; P
    .byte $38,$44,$44,$44,$44,$4c,$3c  ; Q
    .byte $78,$44,$44,$78,$50,$48,$44  ; R
    .byte $3c,$40,$40,$38,$04,$04,$78  ; S
    .byte $7c,$10,$10,$10,$10,$10,$10  ; T
    .byte $44,$44,$44,$44,$44,$44,$38  ; U
    .byte $44,$44,$44,$44,$44,$28,$10  ; V
    .byte $44,$44,$44,$54,$54,$54,$28  ; W
    .byte $44,$44,$28,$10,$28,$44,$44  ; X
    .byte $44,$44,$44,$28,$10,$10,$10  ; Y
    .byte $7c,$04,$08,$10,$20,$40,$7c  ; Z
