
extern printf
extern fflush
extern rand
extern srand
extern time
extern _kbhit
extern _getch
extern Sleep
extern GetStdHandle
extern GetConsoleMode
extern SetConsoleMode
extern SetConsoleOutputCP
extern SetConsoleCP
extern ExitProcess

default rel
global main

%define COLS 60
%define ROWS 30

STD_OUTPUT_HANDLE               equ -11
ENABLE_VIRTUAL_TERMINAL_PROCESSING equ 4

section .data
hidecursor:   db 27, '[?25l', 0
showcursor:   db 27, '[?25h', 0
cursortotop:  db 27, '[%iA', 0
cursortotop2: db 27, '[%iF', 0
gameoverstr:  db 27, '[%iB', 27, '[%iC Game Over! ', 0
tailstr:      db 27, '[%iB', 27, '[%iC·', 0
headstr:      db 27, '[%iB', 27, '[%iC▓', 0
applestr:     db 27, '[%iB', 27, '[%iC❤', 0

section .bss
data:   resb 1
buf:    resq COLS * ROWS + 1
x:      resq 1024
y:      resq 1024
xdir:   resq 1
ydir:   resq 1
head:   resq 1
tail:   resq 1
applex: resq 1
appley: resq 1
conmode: resd 1

section .text
init:
    push  rbp
    sub   rsp, 48

    ; Hide cursor
    lea   rcx, [hidecursor]
    call  printf
    xor   ecx, ecx
    call  fflush

    ; Seed RNG with current time: srand(time(NULL))
    xor   ecx, ecx
    call  time
    mov   rcx, rax
    call  srand

    ; UTF-8 console
    mov   ecx, 65001
    call  SetConsoleOutputCP
    mov   ecx, 65001
    call  SetConsoleCP

    ; Enable ANSI escape processing on stdout
    mov   ecx, STD_OUTPUT_HANDLE
    call  GetStdHandle
    mov   rbx, rax
    lea   rdx, [conmode]
    mov   rcx, rbx
    call  GetConsoleMode
    test  eax, eax
    jz    .done                   ; not a console (redirected output)
    mov   eax, [conmode]
    or    eax, ENABLE_VIRTUAL_TERMINAL_PROCESSING
    mov   [conmode], eax
    mov   edx, [conmode]
    mov   rcx, rbx
    call  SetConsoleMode
.done:
    add   rsp, 48
    pop   rbp
    ret

exit:
    sub   rsp, 40
    lea   rcx, [showcursor]
    call  printf
    xor   ecx, ecx
    call  fflush
    xor   ecx, ecx
    call  ExitProcess

render_table:
    push  rdi
    sub   rsp, 32
    ; top line
    mov   rdi, buf
    mov   rax, '┌'
    stosd
    dec   rdi
    mov   rcx, COLS
    mov   rax, '─'
_r0:
    stosd
    dec   rdi
    dec   rcx
    jnz   _r0
    mov   rax, '┐'
    stosd
    mov   byte [rdi - 1], 10 ; new line

    ; mid lines
    mov   rsi, ROWS
_r1:
    mov   rax, '│'
    stosd
    dec   rdi
    mov   rcx, COLS
    mov   ax, '·'
    rep   stosw
    mov   eax, '│'
    stosd
    mov   byte [rdi - 1], 10
    dec   rsi
    jnz   _r1

    ; bottom line
    mov   rax, '└'
    stosd
    dec   rdi
    mov   rcx, COLS
    mov   rax, '─'
_r2:
    stosd
    dec   rdi
    dec   rcx
    jnz   _r2
    mov   rax, '┘'
    stosd
    mov   byte [rdi - 1], 10 ; new line

    mov   rcx, buf
    call  printf

    lea   rcx, [cursortotop]
    mov   edx, ROWS + 2
    call  printf

    add   rsp, 32
    pop   rdi
    ret

main:
    push  rbp
    sub   rsp, 32                 ; shadow space for all calls below

    call  init

main_loop:
    call  render_table

    mov   qword [tail], 0
    mov   qword [head], 0
    mov   qword [x], COLS / 2
    mov   qword [y], ROWS / 2
    mov   qword [xdir], 1
    mov   qword [ydir], 0
    mov   qword [applex], -1

loop:
    lea   rbp, [data]

    cmp   qword [applex], 0
    jge   apple_exists

    ; Create new apple
    call  rand
    xor   rdx, rdx
    mov   rbx, COLS
    div   rbx
    mov   [applex], rdx
    call  rand
    xor   rdx, rdx
    mov   rbx, ROWS
    div   rbx
    mov   [appley], rdx

    ; New apple on the snake?
    mov   rdi, [head]
    mov   rax, [applex]
    mov   rbx, [appley]
    mov   rsi, [tail]
q3:
    cmp   rsi, [head]
    jz    q5
    cmp   [rbp + (x - data) + rsi * 8], rax
    jnz   q4
    cmp   [rbp + (y - data) + rsi * 8], rbx
    jnz   q4
    mov   qword [applex], -1
q4:
    inc   rsi
    and   rsi, 1023
    jmp   q3
q5:

    ; Draw apple
    cmp   qword [applex], 0
    jl    apple_exists
    lea   rcx, [applestr]
    mov   rdx, [appley]
    mov   r8, [applex]
    inc   rdx
    inc   r8
    call  printf
    lea   rcx, [cursortotop2]
    mov   rdx, [appley]
    inc   rdx
    call  printf

apple_exists:

    ; Clear snake tail
    mov   rbx, [tail]
    lea   rcx, [tailstr]
    mov   rdx, [rbp + (y - data) + rbx * 8]
    mov   r8, [rbp + (x - data) + rbx * 8]
    inc   rdx
    inc   r8
    call  printf

    mov   rbx, [tail]
    lea   rcx, [cursortotop2]
    mov   rdx, [rbp + (y - data) + rbx * 8]
    inc   rdx
    call  printf

    ; Eat apple?
    mov   rbx, [head]
    mov   rax, [rbp + (x - data) + rbx * 8]
    cmp   eax, [applex]
    jnz   not_on_apple
    mov   rax, [rbp + (y - data) + rbx * 8]
    cmp   eax, [appley]
    jnz   not_on_apple

    mov   qword [applex], -1
    jmp   apple_is_eaten

not_on_apple:
    ; Move tail
    mov   rbx, [tail]
    inc   rbx
    and   rbx, 1023
    mov   [tail], rbx
apple_is_eaten:

    ; Move head
    mov   rbx, [head]
    mov   rax, rbx
    inc   rbx
    and   rbx, 1023

    mov   rcx, [rbp + (x - data) + rax * 8]
    add   rcx, [xdir]
    cmp   rcx, COLS
    jb    ok0
    jge   o1
    add   rcx, COLS
    jmp   ok0
o1:
    sub   rcx, COLS
ok0:
    mov   [rbp + (x - data) + rbx * 8], rcx

    mov   rdx, [rbp + (y - data) + rax * 8]
    add   rdx, [ydir]
    cmp   rdx, ROWS
    jb    ok2
    jge   o2
    add   rdx, ROWS
    jmp   ok2
o2:
    sub   rdx, ROWS
ok2:
    mov   [rbp + (y - data) + rbx * 8], rdx
    mov   [head], rbx

    ; Check gameover
    mov   rdi, [head]
    mov   rax, [rbp + (x - data) + rdi * 8]
    mov   rbx, [rbp + (y - data) + rdi * 8]
    mov   rsi, [tail]
r3:
    cmp   rsi, [head]
    jz    r5
    cmp   [rbp + (x - data) + rsi * 8], rax
    jnz   r4
    cmp   [rbp + (y - data) + rsi * 8], rbx
    jz    gameover
r4:
    inc   rsi
    and   rsi, 1023
    jmp   r3
r5:

    ; Draw head
    mov   rbx, [head]
    lea   rcx, [headstr]
    mov   rdx, [rbp + (y - data) + rbx * 8]
    mov   r8, [rbp + (x - data) + rbx * 8]
    inc   rdx
    inc   r8
    call  printf
    lea   rcx, [cursortotop2]
    mov   rbx, [head]
    mov   rdx, [rbp + (y - data) + rbx * 8]
    inc   rdx
    call  printf
    xor   ecx, ecx
    call  fflush

    ; Delay
    mov   ecx, 83                 ; ~12 fps, like usleep(5000000/60)
    call  Sleep

    ; read keyboard
    call  _kbhit
    test  eax, eax
    jz    nokey

    call  _getch
    cmp   al, 27
    jz    exit
    cmp   al, 'q'
    jz    exit

    cmp   al, 'a'   ; left
    jnz   noth
    cmp   qword [xdir], 1
    jz    noth
    mov   qword [xdir], -1
    mov   qword [ydir], 0
noth:
    cmp   al, 'd'   ; right
    jnz   notl
    cmp   qword [xdir], -1
    jz    notl
    mov   qword [xdir], 1
    mov   qword [ydir], 0
notl:
    cmp   al, 's'   ; down
    jnz   notj
    cmp   qword [ydir], -1
    jz    notj
    mov   qword [xdir], 0
    mov   qword [ydir], 1
notj:
    cmp   al, 'w'   ; up
    jnz   notk
    cmp   qword [ydir], 1
    jz    notk
    mov   qword [xdir], 0
    mov   qword [ydir], -1
notk:

nokey:
    jmp   loop

gameover:
    ; Show gameover
    lea   rcx, [gameoverstr]
    mov   edx, ROWS / 2
    mov   r8d, COLS / 2 - 5
    call  printf
    lea   rcx, [cursortotop2]
    mov   edx, ROWS / 2
    call  printf

    call  _getch
    jmp   main_loop