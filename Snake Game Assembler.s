    .data

tablero:        .space 867
filas:          .word 17
columnas:       .word 51

cls:            .asciz "\x1b[H\x1b[2J"
lencls = . - cls

guion:          .asciz "\x1b[1;34m-\x1b[0m"
barra:          .asciz "\x1b[1;34m|\x1b[0m"
espacio:        .asciz " "
asterisco:      .asciz "\x1b[1;32m*\x1b[0m"         @ cuerpo
borde_titulo:   .asciz "*"
cabeza_str:     .asciz "\x1b[1;33m@\x1b[0m"         @ cabeza
manzana_str:    .asciz "\x1b[1;31mM\x1b[0m"
obstaculo_str:  .asciz "\x1b[1;34m#\x1b[0m"
titulo:         .asciz "\x1b[1;32m> LA VIBORITA <\x1b[0m"
info:           .asciz "\x1b[1;36mPUNTAJE: 00  |  NIVEL: \x1b[0m"
salto:          .asciz "\n"
msg_salir:      .asciz "\x1b[1;33m\nSaliendo del juego...\x1b[0m\n"
msg_invalida:   .asciz "\x1b[1;31mTecla no valida!, ingresar otra por favor: \x1b[0m"
msg_gameover:   .asciz "\x1b[1;31m\nGAME OVER\n\x1b[0m"
msg_inicio:     .asciz "\x1b[1;33m\nJUEGO \"LA VIBORITA\"\nPara jugar, mueve con WASD. Para salir presiona Q.\x1b[0m\n"
msg_nombre:     .asciz "\nIngrese su nombre: "
msg_scores:     .asciz "\x1b[1;35m\n--- ULTIMOS 3 PUNTAJES ---\x1b[0m\n"

outbuf:         .space 128
nombre:         .space 32
file_name:      .asciz "puntajes.txt"

largo_vibora:   .word 4

vibora_fila:    .space 400
vibora_col:     .space 400

ultima_tecla:   .word 0
manzana_fila:   .word -1
manzana_col:    .word -1
seed:           .word 37
nivel:          .word 1

obstaculos_fila:   .space 200
obstaculos_col:    .space 200
cant_obstaculos:   .word 0


    .text
    .global main

@ ======================================
@ MAIN
@ ======================================
main:
    @ Semilla aleatoria básica: time() mezclado con SP, PC y una constante
    MOV r7, #13
    MOV r0, #0
    SWI 0
    EOR r0, r0, sp
    ADD r0, r0, pc
    LDR r2, =12345
    ADD r0, r0, r2
    LDR r1, =seed
    STR r0, [r1]

    BL limpiar_pantalla
    LDR r0, =msg_inicio
    BL imprimir_cadena

    LDR r0, =msg_nombre
    BL imprimir_cadena
    BL leer_nombre

    BL iniciar_vibora
    BL generar_manzana
    BL actualizar_info
    BL generar_obstaculos
    BL limpiar_pantalla
    BL imprimir_tablero
    B  movimientos

fin_programa:
    BL guardar_puntaje
    BL mostrar_puntajes
    MOV r7, #1
    SWI 0

@ ======================================
@ ENTRADA: leer nombre (hasta 31 bytes)
@ ======================================
.fnstart
leer_nombre:
    PUSH {lr}
    MOV r7, #3              @ read
    MOV r0, #0              @ stdin
    LDR r1, =nombre
    MOV r2, #31
    SWI 0
    POP {lr}
    BX lr
.fnend

@ ======================================
@ ARCHIVO: guardar "nombre puntaje\n"
@ ======================================
.fnstart
guardar_puntaje:
    PUSH {r0-r8, lr}

    @ Abrir O_WRONLY, si falla crear O_CREAT|O_WRONLY 0644
    LDR r0, =file_name
    MOV r1, #1
    MOV r7, #5
    SWI 0
    MOV r6, r0
    CMP r6, #0
    BGE gp_abierto_ok

    LDR r0, =file_name
    MOV r1, #0x241
    MOV r2, #420
    MOV r7, #5
    SWI 0
    MOV r6, r0

gp_abierto_ok:
    @ lseek(fd, 0, SEEK_END)
    MOV r0, r6
    MOV r1, #0
    MOV r2, #2
    MOV r7, #19
    SWI 0

    @ Sanitizar nombre: reemplazar '\n' por ' '
    LDR r0, =nombre
    MOV r1, r0
    MOV r2, #0
gp_len_loop:
    LDRB r3, [r1, r2]
    CMP  r3, #0
    BEQ  gp_len_fin
    CMP  r3, #10
    BNE  gp_len_cont
    MOV  r3, #' '
    STRB r3, [r1, r2]
gp_len_cont:
    ADD  r2, r2, #1
    B    gp_len_loop
gp_len_fin:

    @ Escribir nombre
    MOV r0, r6
    LDR r1, =nombre
    MOV r7, #4
    SWI 0

    @ Espacio
    LDR r0, =espacio
    MOV r1, r0
    MOV r2, #1
    MOV r0, r6
    MOV r7, #4
    SWI 0

    @ Escribir puntaje (dos digitos en info +16)
    LDR r0, =info
    ADD r0, r0, #16
    MOV r1, r0
    MOV r2, #2
    MOV r0, r6
    MOV r7, #4
    SWI 0

    @ Nueva linea
    LDR r0, =salto
    MOV r1, r0
    MOV r2, #1
    MOV r0, r6
    MOV r7, #4
    SWI 0

    @ Cerrar
    MOV r7, #6
    MOV r0, r6
    SWI 0

    POP {r0-r8, lr}
    BX lr
.fnend

@ ======================================
@ ARCHIVO: mostrar Ultimos 3 puntajes
@ ======================================
.fnstart
mostrar_puntajes:
    PUSH {r0-r9, lr}

    LDR r0, =msg_scores
    BL  imprimir_cadena

    @ Abrir lectura
    LDR r0, =file_name
    MOV r1, #0
    MOV r7, #5
    SWI 0
    MOV r6, r0
    CMP r6, #0
    BLT mp_sin_archivo

    @ Leer hasta 512 bytes
    LDR r1, =outbuf
    MOV r2, #512
    MOV r0, r6
    MOV r7, #3
    SWI 0
    MOV r5, r0
    CMP r5, #0
    BLE mp_sin_archivo

    @ Buscar 3 '\n' desde el final
    LDR r8, =outbuf
    ADD r1, r8, r5
    MOV r4, #0
mp_buscar_final:
    CMP r1, r8
    BEQ mp_desde_inicio
    SUB r1, r1, #1
    LDRB r3, [r1]
    CMP  r3, #10
    BNE  mp_buscar_final
    ADD  r4, r4, #1
    CMP  r4, #3
    BLE  mp_buscar_final
    ADD  r1, r1, #1
    B    mp_mostrar

mp_desde_inicio:
    LDR r1, =outbuf

mp_mostrar:
    @ write(1, r1, fin-r1)
    LDR r0, =outbuf
    ADD r2, r0, r5
    SUB r2, r2, r1
    MOV r7, #4
    MOV r0, #1
    SWI 0

mp_sin_archivo:
    MOV r7, #6
    MOV r0, r6
    SWI 0
    POP {r0-r9, lr}
    BX lr
.fnend

@ ======================================
@ ESTADO INICIAL DE LA ViIBORA
@ ======================================
.fnstart
iniciar_vibora:
    PUSH {lr}
    LDR r0, =vibora_fila
    MOV r1, #9
    MOV r2, #0
iv_fila_loop:
    CMP r2, #4
    BEQ iv_cols
    STR r1, [r0, r2, LSL #2]
    ADD r2, r2, #1
    B   iv_fila_loop
iv_cols:
    LDR r0, =vibora_col
    MOV r1, #24
    MOV r2, #0
iv_col_loop:
    CMP r2, #4
    BEQ iv_fin
    ADD r3, r1, r2
    STR r3, [r0, r2, LSL #2]
    ADD r2, r2, #1
    B   iv_col_loop
iv_fin:
    POP {lr}
    BX  lr
.fnend

@ ======================================
@ HUD: puntaje (largo-4) y nivel (1 + cada 5 manzanas)
@ ======================================
.fnstart
actualizar_info:
    PUSH {r0-r6, lr}
    LDR r0, =largo_vibora
    LDR r1, [r0]
    SUB r1, r1, #4

    @ Puntaje dos digitos
    MOV r2, #10
    MOV r3, r1
    MOV r4, #0
ai_div:
    CMP r3, #10
    BLT ai_dec_ok
    SUB r3, r3, r2
    ADD r4, r4, #1
    B   ai_div
ai_dec_ok:
    LDR r0, =info
    ADD r0, r0, #16
    ADD r5, r4, #'0'
    STRB r5, [r0]
    ADD r0, r0, #1
    ADD r5, r3, #'0'
    STRB r5, [r0]

    @ Nivel
    MOV r6, #1
    MOV r4, r1
ai_nivel:
    CMP r4, #5
    BLT ai_nivel_ok
    SUB r4, r4, #5
    ADD r6, r6, #1
    B   ai_nivel
ai_nivel_ok:
    LDR r0, =nivel
    STR r6, [r0]
    LDR r0, =info
    ADD r0, r0, #29
    ADD r1, r6, #'0'
    STRB r1, [r0]
    POP {r0-r6, lr}
    BX  lr
.fnend

@ ======================================
@ CLEAR: write(1, cls, lencls)
@ ======================================
.fnstart
limpiar_pantalla:
    PUSH {lr}
    MOV r0, #1
    LDR r1, =cls
    LDR r2, =lencls
    MOV r7, #4
    SWI 0
    POP {lr}
    BX  lr
.fnend

@ ======================================
@ DIBUJAR TABLERO (bordes, cabecera, vibora, manzana, obst.)
@ ======================================
.fnstart
imprimir_tablero:
    PUSH {lr}
    MOV r4, #0
it_filas:
    CMP r4, #17
    BEQ it_fin
    MOV r5, #0
it_cols:
    CMP r5, #51
    BEQ it_fin_fila

    @ Bordes horizontales
    CMP r4, #0
    BEQ it_guion
    CMP r4, #4
    BEQ it_guion
    CMP r4, #14
    BEQ it_guion
    CMP r4, #16
    BEQ it_guion
    @ Bordes verticales
    CMP r5, #0
    BEQ it_barra
    CMP r5, #50
    BEQ it_barra

    @ Cabecera e info
    CMP r4, #1
    BEQ fila_titulo
    CMP r4, #2
    BEQ fila_titulo
    CMP r4, #3
    BEQ fila_titulo
    CMP r4, #15
    BEQ fila_info

    @ Vibora
    BL es_parte_de_vibora
    CMP r0, #1
    BEQ it_cabeza
    CMP r0, #2
    BEQ it_cuerpo

    @ Obstáculo
    BL es_obstaculo
    CMP r0, #1
    BEQ it_obstaculo

    @ Manzana
    LDR r6, =manzana_fila
    LDR r7, [r6]
    LDR r6, =manzana_col
    LDR r8, [r6]
    CMP r7, #-1
    BEQ it_vacio
    CMP r4, r7
    BNE it_vacio
    CMP r5, r8
    BNE it_vacio
    LDR r0, =manzana_str
    BL  imprimir_cadena
    B   it_next

it_vacio:
    LDR r0, =espacio
    BL  imprimir_cadena
    B   it_next

it_cabeza:
    LDR r0, =cabeza_str
    BL  imprimir_cadena
    B   it_next

it_cuerpo:
    LDR r0, =asterisco
    BL  imprimir_cadena
    B   it_next

it_obstaculo:
    LDR r0, =obstaculo_str
    BL  imprimir_cadena
    B   it_next

it_guion:
    LDR r0, =guion
    BL  imprimir_cadena
    B   it_next

it_barra:
    LDR r0, =barra
    BL  imprimir_cadena
    B   it_next

@ Cabecera: marco y titulo
fila_titulo:
    CMP r4, #1
    BEQ fila_titulo_borde
    CMP r4, #2
    BEQ fila_titulo_centro
    CMP r4, #3
    BEQ fila_titulo_borde
    B   it_next

fila_titulo_borde:
    CMP r5, #16
    LDR r0, =espacio
    BLT imprimir_cadena
    CMP r5, #34
    LDR r0, =espacio
    BGT imprimir_cadena
    LDR r0, =asterisco
    BL  imprimir_cadena
    B   it_next

fila_titulo_centro:
    CMP r5, #16
    BEQ it_ast_titulo
    CMP r5, #17
    BEQ it_ast_titulo
    CMP r5, #33
    BEQ it_ast_titulo
    CMP r5, #34
    BEQ it_ast_titulo
    CMP r5, #18
    BEQ it_impr_titulo
    LDR r0, =espacio
    BL  imprimir_cadena
    B   it_next

it_impr_titulo:
    LDR r0, =titulo
    BL  imprimir_cadena
    ADD r5, r5, #14
    B   it_next

it_ast_titulo:
    LDR r0, =asterisco
    BL  imprimir_cadena
    B   it_next

fila_info:
    CMP r5, #14
    BEQ it_impr_info
    LDR r0, =espacio
    BL  imprimir_cadena
    B   it_next

it_impr_info:
    LDR r0, =info
    BL  imprimir_cadena
    ADD r5, r5, #22
    B   it_next

it_next:
    ADD r5, r5, #1
    B   it_cols

it_fin_fila:
    LDR r0, =salto
    BL  imprimir_cadena
    ADD r4, r4, #1
    B   it_filas

it_fin:
    POP {lr}
    BX  lr
.fnend

@ ======================================
@ MANZANA ALEATORIA (evita pisar vibora)
@ ======================================
.fnstart
generar_manzana:
    PUSH {r4-r9, lr}
    LDR r4, =manzana_fila
    LDR r5, [r4]
    CMP r5, #-1
    BNE gm_ok

gm_retry:
    MOV r0, #5
    MOV r1, #13
    BL  pseudo_random_in_range
    LDR r6, =manzana_fila
    STR r0, [r6]

    MOV r0, #1
    MOV r1, #45
    BL  pseudo_random_in_range
    LDR r6, =manzana_col
    STR r0, [r6]

    @ Evitar vibora
    LDR r4, =manzana_fila
    LDR r7, [r4]
    LDR r4, =manzana_col
    LDR r8, [r4]
    MOV r4, r7
    MOV r5, r8
    BL  es_parte_de_vibora
    CMP r0, #0
    BNE gm_invalida
    B   gm_ok

gm_invalida:
    LDR r4, =manzana_fila
    MOV r5, #-1
    STR r5, [r4]
    B   gm_retry

gm_ok:
    POP {r4-r9, lr}
    BX  lr
.fnend

@ ======================================
@ RNG LCG: r0=min, r1=max -> r0 en [min..max]
@ ======================================
.fnstart
pseudo_random_in_range:
    PUSH {r2-r8, lr}
    LDR r2, =seed
    LDR r3, [r2]

    @ LCG: x = x*1664525 + 1013904223
    LDR r7, =1664525
    MUL r8, r3, r7
    LDR r7, =1013904223
    ADD r3, r8, r7
    EOR r3, r3, sp
    STR r3, [r2]

    @ Mapear a rango
    SUB r4, r1, r0
    ADD r4, r4, #1
    UDIV r5, r3, r4
    MUL  r6, r5, r4
    SUB  r5, r3, r6
    ADD  r0, r0, r5
    POP {r2-r8, lr}
    BX   lr
.fnend

@ ======================================
@ ¿(r4,r5) pertenece a la vibora? r0: 0 no, 1 cabeza, 2 cuerpo
@ ======================================
.fnstart
es_parte_de_vibora:
    PUSH {r1-r3, lr}
    MOV  r0, #0
    LDR  r1, =vibora_fila
    LDR  r2, =vibora_col
    LDR  r3, =largo_vibora
    LDR  r3, [r3]
    MOV  r6, #0
epv_loop:
    CMP  r6, r3
    BEQ  epv_fin
    LDR  r7, [r1, r6, LSL #2]
    LDR  r8, [r2, r6, LSL #2]
    CMP  r4, r7
    BNE  epv_next
    CMP  r5, r8
    BEQ  epv_hit
epv_next:
    ADD  r6, r6, #1
    B    epv_loop
epv_hit:
    CMP  r6, #0
    MOVEQ r0, #1
    MOVNE r0, #2
epv_fin:
    POP  {r1-r3, lr}
    BX   lr
.fnend

@ ======================================
@ INPUT: espera tecla valida (WASD) o Q para salir
@ ======================================
.fnstart
validacion_ingreso:
    PUSH {lr}
leer_tecla:
    MOV r7, #3
    MOV r0, #0
    LDR r1, =outbuf
    MOV r2, #1
    SWI 0

    LDR  r1, =outbuf
    LDRB r0, [r1]

    CMP r0, #10           @ LF
    BEQ leer_tecla
    CMP r0, #13           @ CR
    BEQ leer_tecla

    CMP r0, #'W'
    BEQ tecla_valida
    CMP r0, #'w'
    BEQ tecla_valida
    CMP r0, #'A'
    BEQ tecla_valida
    CMP r0, #'a'
    BEQ tecla_valida
    CMP r0, #'S'
    BEQ tecla_valida
    CMP r0, #'s'
    BEQ tecla_valida
    CMP r0, #'D'
    BEQ tecla_valida
    CMP r0, #'d'
    BEQ tecla_valida
    CMP r0, #'Q'
    BEQ salir
    CMP r0, #'q'
    BEQ salir

    LDR r0, =msg_invalida
    BL  imprimir_cadena
    B   leer_tecla

tecla_valida:
    LDR r1, =ultima_tecla
    STR r0, [r1]
    POP {lr}
    BX  lr

salir:
    LDR r0, =msg_salir
    BL  imprimir_cadena
    BL  fin_programa
.fnend

@ ======================================
@ LOOP PRINCIPAL: movimiento + colisiones
@ ======================================
.fnstart
movimientos:
    PUSH {lr}
bucle_mov:
    BL  validacion_ingreso
    LDR r1, =ultima_tecla
    LDR r0, [r1]

    LDR r1, =vibora_fila
    LDR r2, =vibora_col
    LDR r3, =largo_vibora
    LDR r3, [r3]
    SUB r3, r3, #1

@ Desplazar cuerpo
desplazar:
    CMP r3, #0
    BEQ mover_cabeza
    SUB r4, r3, #1
    LDR r5, [r1, r4, LSL #2]
    STR r5, [r1, r3, LSL #2]
    LDR r5, [r2, r4, LSL #2]
    STR r5, [r2, r3, LSL #2]
    SUB r3, r3, #1
    B   desplazar

@ Mover cabeza segun tecla
mover_cabeza:
    LDR r1, =vibora_fila
    LDR r2, =vibora_col
    LDR r4, [r1]
    LDR r5, [r2]

    CMP r0, #'W'
    BEQ mov_arriba
    CMP r0, #'w'
    BEQ mov_arriba
    CMP r0, #'S'
    BEQ mov_abajo
    CMP r0, #'s'
    BEQ mov_abajo
    CMP r0, #'A'
    BEQ mov_izq
    CMP r0, #'a'
    BEQ mov_izq
    CMP r0, #'D'
    BEQ mov_der
    CMP r0, #'d'
    BEQ mov_der
    B   continuar_mov

mov_arriba:
    SUB r4, r4, #1
    CMP r4, #5
    BLT game_over
    B   check_colisiones
mov_abajo:
    ADD r4, r4, #1
    CMP r4, #13
    BGT game_over
    B   check_colisiones
mov_izq:
    SUB r5, r5, #1
    CMP r5, #1
    BLT game_over
    B   check_colisiones
mov_der:
    ADD r5, r5, #1
    CMP r5, #49
    BGT game_over
    B   check_colisiones

check_colisiones:
    @ Obstaculo
    BL  es_obstaculo
    CMP r0, #1
    BEQ game_over

    @ Cuerpo (omite cabeza)
    LDR r6, =largo_vibora
    LDR r6, [r6]
    MOV r3, #1
colision_cuerpo_loop:
    CMP r3, r6
    BEQ actualizar_cabeza
    LDR r7, [r1, r3, LSL #2]
    LDR r8, [r2, r3, LSL #2]
    CMP r4, r7
    BNE sigue_cuerpo
    CMP r5, r8
    BEQ game_over
sigue_cuerpo:
    ADD r3, r3, #1
    B   colision_cuerpo_loop

actualizar_cabeza:
    STR r4, [r1]
    STR r5, [r2]

    @ Comer manzana
    LDR r9,  =manzana_fila
    LDR r10, [r9]
    CMP r10, #-1
    BEQ no_comio
    CMP r4, r10
    BNE no_comio
    LDR r9,  =manzana_col
    LDR r10, [r9]
    CMP r5, r10
    BNE no_comio

    @ Crecer: duplicar cola
    LDR r11, =largo_vibora
    LDR r12, [r11]
    CMP r12, #100
    BGE despues_de_crecer
    SUB r0,  r12, #1
    LDR r6,  =vibora_fila
    LDR r7,  [r6, r0, LSL #2]
    STR r7,  [r6, r12, LSL #2]
    LDR r6,  =vibora_col
    LDR r7,  [r6, r0, LSL #2]
    STR r7,  [r6, r12, LSL #2]
    ADD r12, r12, #1
    STR r12, [r11]

despues_de_crecer:
    @ HUD y reapariciones
    LDR r9, =manzana_fila
    MOV r10, #-1
    STR r10, [r9]

    BL  actualizar_info
    BL  generar_manzana
    BL  generar_obstaculos

no_comio:
    BL  limpiar_pantalla
    BL  imprimir_tablero
continuar_mov:
    B   bucle_mov

game_over:
    LDR r0, =msg_gameover
    BL  imprimir_cadena
    B   fin_programa
.fnend

@ ======================================
@ OBSTÁCULOS: 5*(nivel-1) posiciones validas
@ ======================================
.fnstart
generar_obstaculos:
    PUSH {r4-r12, lr}

    LDR r4, =nivel
    LDR r5, [r4]
    CMP r5, #1
    BEQ go_sin

    SUB r5, r5, #1
    MOV r6, #5
    MUL r7, r5, r6                  @ cantidad a generar

    LDR r8, =cant_obstaculos
    STR r7, [r8]

    LDR r9,  =obstaculos_fila
    LDR r10, =obstaculos_col
    MOV r11, #0

gen_obs_loop:
    CMP r11, r7
    BEQ fin_gen_obs

    MOV r12, #0                     @ limite de reintentos
retry_obs:
    ADD r12, r12, #1
    CMP r12, #200
    BEQ fin_gen_obs

    @ Candidata dentro del area jugable
    MOV r0, #5
    MOV r1, #13
    BL  pseudo_random_in_range
    MOV r4, r0

    MOV r0, #1
    MOV r1, #45
    BL  pseudo_random_in_range
    MOV r5, r0

    @ Evitar vibora
    MOV r6, r4
    MOV r12, r5
    MOV r4, r6
    MOV r5, r12
    BL  es_parte_de_vibora
    CMP r0, #0
    BNE retry_obs

    @ Evitar manzana
    LDR r0, =manzana_fila
    LDR r1, [r0]
    CMP r4, r1
    BEQ retry_obs
    LDR r0, =manzana_col
    LDR r1, [r0]
    CMP r5, r1
    BEQ retry_obs

    @ Evitar duplicados
    MOV r6, #0
chk_dupe:
    CMP r6, r11
    BEQ save_obs
    LDR r1, [r9,  r6, LSL #2]
    LDR r2, [r10, r6, LSL #2]
    CMP r4, r1
    BNE next_dupe
    CMP r5, r2
    BEQ retry_obs
next_dupe:
    ADD r6, r6, #1
    B   chk_dupe

save_obs:
    STR r4, [r9,  r11, LSL #2]
    STR r5, [r10, r11, LSL #2]
    ADD r11, r11, #1
    B   gen_obs_loop

fin_gen_obs:
    B   go_out

go_sin:
    LDR r0, =cant_obstaculos
    MOV r1, #0
    STR r1, [r0]

go_out:
    POP {r4-r12, lr}
    BX  lr
.fnend

@ ======================================
@ ¿(r4,r5) es obstaculo? r0=1 si si
@ ======================================
.fnstart
es_obstaculo:
    PUSH {r1-r8, lr}
    MOV r0, #0
    LDR r1, =cant_obstaculos
    LDR r2, [r1]
    CMP r2, #0
    BEQ eo_fin
    LDR r1, =obstaculos_fila
    LDR r3, =obstaculos_col
    MOV r6, #0
eo_loop:
    CMP r6, r2
    BEQ eo_fin
    LDR r7, [r1, r6, LSL #2]
    LDR r8, [r3, r6, LSL #2]
    CMP r4, r7
    BNE eo_next
    CMP r5, r8
    BEQ eo_hit
eo_next:
    ADD r6, r6, #1
    B   eo_loop
eo_hit:
    MOV r0, #1
eo_fin:
    POP {r1-r8, lr}
    BX  lr
.fnend

@ ======================================
@ WRITE helper
@ ======================================
.fnstart
imprimir_cadena:
    PUSH {r1-r3, lr}
    MOV  r1, r0
    MOV  r2, #0
ic_len:
    LDRB r3, [r1, r2]
    CMP  r3, #0
    BEQ  ic_listo
    ADD  r2, r2, #1
    B    ic_len
ic_listo:
    MOV r0, #1
    MOV r7, #4
    SWI 0
    POP {r1-r3, lr}
    BX  lr
.fnend

