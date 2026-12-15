.model small
.stack 100h

.data
board       db 'A','A','B','B','C','C','D','D','E','E','F','F','G','G','H','H' ; hidden letters
state       db 16 dup(0)                    ; 0 down, 1 up, 2 matched
first       db 0                            ; first flipped card
second      db 0                            ; second flipped card
moves       dw 0                            ; moves made
score       dw 0                            ; signed score
pairs_left  db 8                            ; pairs not found yet
seed        dw 1234h                        ; random seed
delay_count dw 4                            ; raise for a longer pause
top_scores  dw 40, 10, 70, 20, 50           ; leaderboard
msg_hud     db 'SCORE:            MOVES:            PAIRS LEFT:$'
msg_title   db 'MEMORY MATCH$'
msg_start   db 'PRESS ANY KEY TO START$'
msg_help    db 'PRESS 0-9 OR A-F TO FLIP A CARD$'
msg_over    db 'GAME OVER$'
msg_final   db 'SCORE:       MOVES:$'
msg_top     db 'TOP 5 SCORES$'

.code
    jmp main                        ; skip the procedures

; section 1: screen and display
; put_char(row, column, attr_and_char)
put_char proc
    push bp                         ; save frame pointer
    mov bp, sp                      ; set up frame
    push ax                         ; save registers
    push bx
    push cx
    push es
    mov ax, 0b800h                  ; [R1] video segment
    mov es, ax                      ; es points to screen
    mov ax, [bp+8]                  ; [R6] row from stack
    mov bx, ax                      ; copy row
    mov cl, 6                       ; shift by 6
    shl ax, cl                      ; row times 64
    mov cl, 4                       ; shift by 4
    shl bx, cl                      ; row times 16
    add ax, bx                      ; row times 80
    add ax, [bp+6]                  ; add column
    shl ax, 1                       ; two bytes per cell
    mov bx, ax                      ; bx is the offset
    mov ax, [bp+4]                  ; attribute and character
    mov es:[bx], ax                 ; [R1] write to video memory
    pop es                          ; restore registers
    pop cx
    pop bx
    pop ax
    pop bp
    ret 6
put_char endp

; print_number(row, column, value)  prints 3 digits
print_number proc
    push bp                         ; save frame pointer
    mov bp, sp                      ; set up frame
    sub sp, 2                       ; [R6] local: current column
    push ax                         ; save registers
    push bx
    push cx
    push dx
    mov dx, [bp+6]                  ; start column
    add dx, 2                       ; last digit column
    mov [bp-2], dx                  ; store in local
    mov ax, [bp+4]                  ; value to print
    mov bx, 10                      ; divisor
    mov cx, 3                       ; three digits
pn_loop:
    xor dx, dx                      ; clear high word
    div bx                          ; [R7] divide by 10
    add dl, '0'                     ; digit to ascii
    mov dh, 07h                     ; plain attribute
    push word ptr [bp+8]            ; row
    push word ptr [bp-2]            ; column
    push dx                         ; digit
    call put_char                   ; draw the digit
    dec word ptr [bp-2]             ; move left
    loop pn_loop                    ; [R4] next digit
    pop dx                          ; restore registers
    pop cx
    pop bx
    pop ax
    mov sp, bp                      ; drop the local
    pop bp
    ret 6
print_number endp

; print_str - dh = row, dl = column, si = string (changes ax, bx, dl, si)
print_str proc
    xor bx, bx                      ; clear bx
ps_loop:
    mov al, [si]                    ; [R2] register indirect
    cmp al, '$'                     ; end marker
    je ps_done                      ; stop at marker
    mov ah, 07h                     ; plain attribute
    mov bl, dh                      ; row
    push bx
    mov bl, dl                      ; column
    push bx
    push ax                         ; attribute and character
    call put_char                   ; draw the character
    inc dl                          ; next column
    inc si                          ; next character
    jmp ps_loop                     ; [R4] unconditional jump
ps_done:
    ret
print_str endp

; draw_card(index, card_state) - draws [X], label when face down
draw_card proc
    push bp                         ; save frame pointer
    mov bp, sp                      ; set up frame
    sub sp, 4                       ; [R6] locals: row and column
    push ax                         ; save registers
    push bx
    push cx
    push dx
    mov bx, [bp+6]                  ; card index
    mov ax, bx                      ; copy index
    mov cl, 2                       ; shift by 2
    shr ax, cl                      ; grid row = index / 4
    shl ax, 1                       ; two screen rows per card row
    add ax, 6                       ; first card row is 6
    mov [bp-2], ax                  ; local screen row
    and bx, 3                       ; grid column = index mod 4
    mov ax, bx                      ; copy column
    mov dx, 6                       ; six columns per card
    mul dx                          ; column times 6
    add ax, 30                      ; first card column is 30
    mov [bp-4], ax                  ; local screen column
    mov bx, [bp+6]                  ; index again
    mov dl, bl                      ; index into dl
    add dl, '0'                     ; make it a digit
    cmp dl, '9'                     ; digit or letter label
    jbe dc_lab                      ; [R3] unsigned ascii check
    add dl, 7                       ; skip to 'A'
dc_lab:
    cmp word ptr [bp+4], 0          ; face down
    je dc_draw                      ; keep the key label
    mov dl, board[bx]               ; [R2] indexed, show letter
dc_draw:
    mov bx, 075bh                   ; left bracket '['
    push word ptr [bp-2]            ; row
    push word ptr [bp-4]            ; column
    push bx
    call put_char
    inc word ptr [bp-4]             ; next column
    mov dh, 07h                     ; plain attribute
    push word ptr [bp-2]
    push word ptr [bp-4]
    push dx                         ; label or letter
    call put_char
    inc word ptr [bp-4]             ; next column
    mov bx, 075dh                   ; right bracket ']'
    push word ptr [bp-2]
    push word ptr [bp-4]
    push bx
    call put_char
    pop dx                          ; restore registers
    pop cx
    pop bx
    pop ax
    mov sp, bp                      ; drop the locals
    pop bp
    ret 4
draw_card endp

; draw_board redraws all 16 cards
draw_board proc
    push si                         ; save si
    xor si, si                      ; card counter
db_loop:
    mov al, state[si]               ; [R2] indexed
    xor ah, ah
    push si                         ; parameter: index
    push ax                         ; parameter: state
    call draw_card
    inc si                          ; next card
    cmp si, 16
    jb db_loop                      ; [R3] unsigned counter
    pop si
    ret
draw_board endp

; draw_hud - prints score, moves and pairs left
draw_hud proc
    xor ax, ax                      ; row 0
    push ax
    mov ax, 9                       ; score column
    push ax
    mov ax, score                   ; [R2] direct addressing
    push ax
    call print_number
    xor ax, ax
    push ax
    mov ax, 27                      ; moves column
    push ax
    mov ax, moves
    push ax
    call print_number
    xor ax, ax
    push ax
    mov ax, 50                      ; pairs column
    push ax
    mov al, pairs_left              ; byte to word
    xor ah, ah
    push ax
    call print_number
    ret
draw_hud endp

; section 2: game logic
main proc
    mov ax, @data                   ; data segment
    mov ds, ax
    mov ax, 0003h                   ; 80x25 text mode
    int 10h
    mov ah, 01h                     ; hide the cursor
    mov cx, 2000h
    int 10h
    mov dh, 0                       ; status labels
    mov dl, 2
    mov si, offset msg_hud
    call print_str
    mov dh, 2                       ; title
    mov dl, 34
    mov si, offset msg_title
    call print_str
    mov dh, 22                      ; start prompt
    mov dl, 29
    mov si, offset msg_start
    call print_str
    call draw_hud                   ; first numbers
    call draw_board                 ; all cards face down
st_wait:
    inc seed                        ; count to randomise seed
    mov ah, 01h                     ; key waiting?
    int 16h
    jz st_wait                      ; [R4] wait loop
    mov ah, 00h                     ; remove the key
    int 16h
    call shuffle                    ; shuffle the letters
    mov dh, 22                      ; help line covers prompt
    mov dl, 24
    mov si, offset msg_help
    call print_str
game_loop:
    cmp pairs_left, 0               ; any pairs left
    ja turn                         ; [R3] unsigned above zero
    jmp game_over                   ; [R4] jump to end state
turn:
    call get_key                    ; first card
    mov first, al
    mov bx, ax
    mov state[bx], 1                ; [R2] flip face up
    call draw_board
    call get_key                    ; second card
    mov second, al
    mov bx, ax
    mov state[bx], 1
    call draw_board
    call check_match                ; compare the cards
    inc moves                       ; two flips, one move
    call draw_hud
    jmp game_loop                   ; [R4] main loop
main endp

; get_key  returns a valid face down card index in ax
get_key proc
gk_wait:
    mov ah, 00h                     ; read a key
    int 16h
    cmp al, 'a'                     ; small letter?
    jb gk_chk                       ; [R3] unsigned, not small
    sub al, 20h                     ; [R7] make it capital
gk_chk:
    cmp al, '0'                     ; below zero
    jb gk_wait                      ; [R3] unsigned, reject
    cmp al, '9'                     ; digit
    jbe gk_digit
    cmp al, 'A'
    jb gk_wait                      ; reject
    cmp al, 'F'
    ja gk_wait                      ; reject
    sub al, 7                       ; letters follow digits
gk_digit:
    sub al, '0'                     ; [R7] ascii to number
    xor ah, ah
    mov bx, ax                      ; bx is the index
    cmp state[bx], 0                ; [R2] face down only
    jne gk_wait
    ret
get_key endp

; check_match  scores the two flipped cards
check_match proc
    xor bx, bx
    mov bl, first
    mov si, bx                      ; si is first card
    mov bl, second                  ; bx is second card
    mov al, board[si]               ; [R2] first letter
    cmp al, board[bx]               ; second letter
    jne mismatch
    add score, 10                   ; match gives 10
    mov state[si], 2                ; both matched
    mov state[bx], 2
    dec pairs_left
    jmp cm_done
mismatch:
    sub score, 2                    ; mismatch costs 2
    cmp score, 0                    ; [R3] signed, may be negative
    jl clamp
    jmp cm_show
clamp:
    mov score, 0                    ; clamp to zero
cm_show:
    call delay                      ; let the player look
    mov state[si], 0                ; flip both back
    mov state[bx], 0
cm_done:
    call draw_board
    ret
check_match endp
