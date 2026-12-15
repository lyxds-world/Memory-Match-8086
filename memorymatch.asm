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
