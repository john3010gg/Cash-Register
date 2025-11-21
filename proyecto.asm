# ==============================================================
# PROYECTO 1: CAJA REGISTRADORA MIPS
# AUTORES: John Garrido, Andrés Ramirez
# ASIGNATURA: CI-3815 Organización del Computador
# ==============================================================

.data
    # Mensajes de sistema
    prompt:           .asciiz "\nIngrese codigo o comando: "
    err_prod:         .asciiz "Error: Producto no encontrado.\n"
    msg_precio:       .asciiz " - Precio: $"
    dot:              .asciiz "."
    newline:          .asciiz "\n"
    msg_total_compra: .asciiz "\nTotal Compra: $"
    msg_lista_vacia:  .asciiz "No hay productos en la compra \n"
    msg_mult:         .asciiz " x"
    msg_resta:        .asciiz " -"
    msg_igual:        .asciiz " = $"
    msg_error_resta:  .asciiz "Error: Intenta borrar mas items de los que existen.\n"
    msg_total_lista:  .asciiz "\nTotal Cierre de Caja: $"
    sangria:          .asciiz "    "
    msg_stock:        .asciiz " Stock Remanente: "
    
    # Buffer de entrada
    buffer:           .space 32   
    
    # Punteros a las cabezas de las listas (Stacks)
    head_lista_efectiva: .word 0  # Ventas acumuladas del dia
    head_compra_actual:  .word 0  # Carrito del cliente actual

.text
.globl main

main:
    # Inicializar listas en null
    la $t0, head_lista_efectiva
    sw $zero, 0($t0)
    la $t0, head_compra_actual
    sw $zero, 0($t0)

    loop_caja:
        # 1. Imprimir Prompt
        li $v0, 4
        la $a0, prompt
        syscall

        # 2. Leer entrada
        li $v0, 8           
        la $a0, buffer      
        li $a1, 32          
        syscall

        # 3. Analizar primer byte
        lb $t0, buffer
        
        beq $t0, 10, loop_caja      # Salto de linea (enter vacio)
        beq $t0, '+', fin_compra    # Totalizar compra
        beq $t0, '*', oper_mult     # Multiplicador
        beq $t0, '-', oper_resta    # Anular items
        beq $t0, '/', cierre_dia    # Reporte dia

        # 4. Procesar como UPC (Numero)
        la $a0, buffer
        jal string_to_int   
        move $s0, $v0       # s0 = UPC
        
        move $a0, $s0       
        jal buscar_producto
        beq $v0, $zero, producto_no_existe
        move $s1, $v0       # s1 = Direccion memoria producto
        
        # Imprimir Nombre
        li $v0, 4
        addi $a0, $s1, 16   
        syscall
        
        # Imprimir Precio Unitario
        li $v0, 4
        la $a0, msg_precio
        syscall

        lw $a0, 8($s1)      # Dolares
        lw $a1, 12($s1)     # Centavos
        jal imprimir_dinero

        # AGREGAR A LA LISTA DE COMPRA ACTUAL
        lw $a0, 0($s1)      # UPC
        lw $a1, 8($s1)      # Dolares
        lw $a2, 12($s1)     # Centavos
        addi $a3, $s1, 16   # Puntero al nombre
        jal new_node_compra
      
        j loop_caja         

    producto_no_existe:
        li $v0, 4
        la $a0, err_prod
        syscall
        j loop_caja
        
    # ==============================================================
    # FIN DE COMPRA (+): Sumar, Descontar Stock, Guardar Log
    # ==============================================================
    fin_compra:
        addi $sp, $sp, -12      
        sw $ra, 0($sp)
        sw $s0, 4($sp)
        sw $s1, 8($sp)
    
        li $s2, 0  # Acumulador Dolares Totales
        li $s3, 0  # Acumulador Centavos Totales
        
        la $t2, head_compra_actual
        lw $s0, 0($t2) 
        beq $s0, $zero, exit_vacio
    
        loop_suma:
            beq $s0, $zero, exit_suma
  
            # Calcular precio total de este nodo (Precio x Cantidad)
            lw $a0, 8($s0)      
            lw $a1, 12($s0)      
            lw $a2, 4($s0)      # Cantidad comprada
            jal multiplicar
            # Retorna v0 (dolares), v1 (centavos)

            # Sumar al total de la factura
            move $a0, $s2 
            move $a1, $s3
            move $a2, $v0
            move $a3, $v1
            jal suma
            move $s2, $v0
            move $s3, $v1
            
            # --- CRITICO: DESCONTAR DEL INVENTARIO AHORA ---
            lw $a0, 0($s0)      # UPC
            lw $a1, 4($s0)      # Cantidad
            jal restar_stock    # Modifica memoria estatica
            
            lw $s0, 16($s0)     # Siguiente nodo
            j loop_suma
        
        exit_suma:
            # Guardar registro para el reporte del dia
            jal copy_compra_lista
            
            # Imprimir Total
            li $v0, 4
            la $a0, msg_total_compra
            syscall
                
            move $a0, $s2        
            move $a1, $s3       
            jal imprimir_dinero
        
            # Limpiar lista de compra (Liberar memoria logica)
            la $t2, head_compra_actual
            sw $zero, 0($t2)
            j end_suma
            
        exit_vacio:
            li $v0, 4
            la $a0, msg_lista_vacia
            syscall
            
        end_suma:
            lw $s1, 8($sp)
            lw $s0, 4($sp)
            lw $ra, 0($sp)
            addi $sp, $sp, 12
            j loop_caja
    
    # ==============================================================
    # OPERACION MULTIPLICAR (*): Modifica ultimo item
    # ==============================================================
    oper_mult:
        la $a0, buffer
        addi $a0, $a0, 1    # Saltar el '*'
        jal string_to_int
        move $s1, $v0       # Multiplicador
    
        la $t0, head_compra_actual
        lw $s0, 0($t0)
        beq $s0, $zero, no_elementos_error
    
        sw $s1, 4($s0)      # Guardar nueva cantidad
    
        # Feedback visual
        li $v0, 4
        lw $a0, 20($s0)     # Nombre
        syscall
    
        li $v0, 4
        la $a0, msg_mult
        syscall
    
        li $v0, 1
        move $a0, $s1
        syscall
    
        li $v0, 4
        la $a0, msg_igual
        syscall
    
        lw $a0, 8($s0)      
        lw $a1, 12($s0)     
        move $a2, $s1       
        jal multiplicar
        move $a0, $v0
        move $a1, $v1
        jal imprimir_dinero
    
        j loop_caja

    no_elementos_error:
        j loop_caja

    # ==============================================================
    # OPERACION RESTA (-): Borrar ultimos N items
    # ==============================================================
    oper_resta:
        la $a0, buffer
        addi $a0, $a0, 1
        jal string_to_int
        move $s1, $v0       # N items a borrar
    
        la $t0, head_compra_actual
        lw $s0, 0($t0)      
        beq $s0, $zero, no_elementos_resta
    
    eliminar_loop:
        beq $s1, $zero, fin_resta
        beq $s0, $zero, error_resta
        
        # Imprimir feedback de borrado
        li $v0, 4
        la $a0, msg_resta
        syscall
        
        li $v0, 4
        lw $a0, 20($s0)     # Nombre
        syscall
        
        li $v0, 4
        la $a0, newline
        syscall

        # Eliminar nodo (Logic Pop)
        lw $t3, 16($s0)     # t3 = siguiente
        la $t0, head_compra_actual
        sw $t3, 0($t0)      # head = siguiente
        
        addi $s1, $s1, -1   # Decrementar contador de borrado
        move $s0, $t3       # Avanzar puntero local
        j eliminar_loop
 
    fin_resta:
        j loop_caja
        
    error_resta:
        li $v0, 4
        la $a0, msg_error_resta
        syscall
        j loop_caja
        
    no_elementos_resta:
        j loop_caja

    # ==============================================================
    # CIERRE DEL DIA (/): Reporte y Salida
    # ==============================================================
    cierre_dia:
        addi $sp, $sp, -12      
        sw $ra, 0($sp)
        sw $s0, 4($sp)
        sw $s1, 8($sp)
    
        li $s2, 0 # Total dia dolares
        li $s3, 0 # Total dia centavos
        
        la $t2, head_lista_efectiva
        lw $s0, 0($t2) 
        beq $s0, $zero, exit_dia_vacio
    
        loop_cierre_dia:
            beq $s0, $zero, exit_cierre_dia
  
            # Calcular monto venta
            lw $a0, 8($s0)      
            lw $a1, 12($s0)      
            lw $a2, 4($s0)      # Cantidad vendida total
            move $s1, $a2
            
            jal multiplicar
            move $s4, $v0
            move $s5, $v1
            
            # --- CONSULTAR STOCK REMANENTE ---
            # No restamos aqui, solo leemos lo que quedo en memoria
            lw $a0, 0($s0)      # UPC
            jal buscar_producto 
            # v0 tiene direccion
            lw $s6, 4($v0)      # Cargar Stock actual de memoria
    
            # Imprimir Reporte Producto
            li $v0, 4
            lw $a0, 20($s0)     # Nombre
            syscall
            
            li $v0, 4
            la $a0, sangria
            syscall
            
            li $v0, 4               
            la $a0, msg_mult
            syscall
    
            li $v0, 1
            move $a0, $s1       # Cantidad Vendida
            syscall
            
            li $v0, 4
            la $a0, msg_stock
            syscall
            
            li $v0, 1
            move $a0, $s6       # Stock Remanente
            syscall
                
            li $v0, 4
            la $a0, msg_igual
            syscall
    
            move $a0, $s4       
            move $a1, $s5
            jal imprimir_dinero
            
            # Sumar al total del dia
            move $a0, $s2 
            move $a1, $s3
            move $a2, $s4
            move $a3, $s5
            jal suma
            move $s2, $v0
            move $s3, $v1
            
            lw $s0, 16($s0)     # Siguiente nodo
            j loop_cierre_dia
        
        exit_cierre_dia:
            li $v0, 4
            la $a0, msg_total_lista
            syscall
                
            move $a0, $s2        
            move $a1, $s3       
            jal imprimir_dinero
        
            # Liberar lista del dia
            la $t2, head_lista_efectiva
            sw $zero, 0($t2)
            j end_cierre_dia
            
        exit_dia_vacio:
            li $v0, 4
            la $a0, msg_lista_vacia
            syscall
            
        end_cierre_dia:
            # Terminar programa
            li $v0, 10
            syscall


# ==============================================================
# SUBRUTINAS AUXILIARES
# ==============================================================

buscar_producto:
    la $t1, P001            
    loop_busqueda:
        lw $t2, 0($t1)      
        li $t3, -1
        beq $t2, $t3, no_encontrado 
        beq $t2, $a0, encontrado
        addi $t1, $t1, 32   
        j loop_busqueda
    encontrado:
        move $v0, $t1
        jr $ra
    no_encontrado:
        li $v0, 0
        jr $ra

imprimir_dinero:
    addi $sp, $sp, -8
    sw $ra, 0($sp)
    sw $s0, 4($sp)
    move $t8, $a1       
    li $v0, 1
    syscall             
    li $v0, 4
    la $a0, dot
    syscall
    bge $t8, 10, print_cents
    li $v0, 1
    li $a0, 0
    syscall
    print_cents:
        li $v0, 1
        move $a0, $t8
        syscall
        li $v0, 4
        la $a0, newline
        syscall
    lw $ra, 0($sp)
    lw $s0, 4($sp)
    addi $sp, $sp, 8
    jr $ra

string_to_int:
    move $t1, $a0 
    li $v0, 0
    string_loop:
        lb $t2, 0($t1)
        beq $t2, $zero, fin_string_loop
        beq $t2, 10, fin_string_loop # Check newline
        blt $t2, '0', fin_string_loop
        bgt $t2, '9', fin_string_loop
        sub $t2, $t2, '0'
        mul $v0, $v0, 10
        add $v0, $v0, $t2
        addi $t1, $t1, 1
        j string_loop
    fin_string_loop:
        jr $ra
 
new_node_compra:
    addi $sp, $sp, -32
    sw   $ra, 0($sp)
    sw   $a0, 8($sp)  # UPC
    sw   $a1, 12($sp) # Dolares
    sw   $a2, 16($sp) # Centavos
    sw   $a3, 20($sp) # Nombre

    li   $v0, 9
    li   $a0, 24
    syscall
    move $t0, $v0        

    lw   $t1, 8($sp)      
    lw   $t2, 12($sp)     
    lw   $t3, 16($sp)    
    lw   $t4, 20($sp)     
    li   $t5, 1           

    sw   $t1, 0($t0)      # UPC
    sw   $t5, 4($t0)      # Cantidad=1
    sw   $t2, 8($t0)      # Dolares
    sw   $t3, 12($t0)     # Centavos
    sw   $zero, 16($t0)   # Next=Null
    sw   $t4, 20($t0)     # Nombre

    la   $t1, head_compra_actual
    lw   $t2, 0($t1)      # Head anterior
    sw   $t2, 16($t0)     # Nuevo->Next = ViejoHead
    sw   $t0, 0($t1)      # Head = Nuevo

    lw   $ra, 0($sp)
    addi $sp, $sp, 32
    jr   $ra
    
# Copia los nodos de compra_actual a lista_efectiva acumulando cantidades
copy_compra_lista:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
        
    la   $s0, head_compra_actual
    lw   $s0, 0($s0)

    loop_copy:
        beq  $s0, $zero, fin_copy
        
        # Buscar si ya existe en lista efectiva (opcional, pero recomendado para agrupar)
        # Para simplificar proyecto, insertamos al frente siempre
        
        lw   $a0, 0($s0)     # UPC
        lw   $a1, 8($s0)     # Dol
        lw   $a2, 12($s0)    # Cent
        lw   $a3, 20($s0)    # Nom
        lw   $t5, 4($s0)     # Cantidad origen
        
        # Crear nodo manual (usando syscall 9 dentro de la logica simplificada)
        # Guardar temp regs
        move $t8, $t5 # Backup cantidad
        move $t9, $s0 # Backup puntero loop
        
        jal new_node_lista_efectiva
        # El nuevo nodo es el head de efectiva. Actualizar su cantidad.
        la $t1, head_lista_efectiva
        lw $t1, 0($t1)
        sw $t8, 4($t1) # Poner cantidad correcta
        
        move $s0, $t9 # Restore
        lw   $s0, 16($s0)
        j    loop_copy

    fin_copy:
        lw   $ra, 0($sp)
        addi $sp, $sp, 4
        jr   $ra

new_node_lista_efectiva:
    # Version simplificada que inserta en lista efectiva
    addi $sp, $sp, -20
    sw $ra, 0($sp)
    sw $a0, 4($sp)
    sw $a1, 8($sp)
    sw $a2, 12($sp)
    sw $a3, 16($sp)
    
    li $v0, 9
    li $a0, 24
    syscall
    move $t0, $v0
    
    lw $t1, 4($sp) # UPC
    lw $t2, 8($sp) # Dol
    lw $t3, 12($sp)# Cent
    lw $t4, 16($sp)# Nom
    
    sw $t1, 0($t0)
    sw $zero, 4($t0) # Cantidad placeholder
    sw $t2, 8($t0)
    sw $t3, 12($t0)
    sw $t4, 20($t0)
    
    la $t1, head_lista_efectiva
    lw $t2, 0($t1)
    sw $t2, 16($t0)
    sw $t0, 0($t1)
    
    lw $ra, 0($sp)
    addi $sp, $sp, 20
    jr $ra

suma:
    add $v0, $a0, $a2 
    add $v1, $a1, $a3 
    bge $v1, 100, overflow_suma
    jr $ra
    overflow_suma:
        addi $v0, $v0, 1
        addi $v1, $v1, -100
        jr $ra
            
multiplicar:
    mul $t0, $a0, $a2          # Dolares * N
    mul $t1, $a1, $a2          # Centavos * N
    li $t3, 100
    div $t1, $t3
    mflo $t4                   # Dolares extra
    mfhi $t1                   # Centavos normalizados
    add $t0, $t0, $t4
    move $v0, $t0
    move $v1, $t1
    jr $ra

restar_stock:
    addi $sp, $sp, -8
    sw $ra, 0($sp)
    sw $s0, 4($sp)
    move $s1, $a1         # Cantidad a restar
    jal buscar_producto
    move $s0, $v0         # Direccion producto
    beq $s0, $zero, rs_fin
    
    lw $t2, 4($s0)        # Stock actual
    sub $t2, $t2, $s1     # Resta
    sw  $t2, 4($s0)       # Guardar en memoria
    
    rs_fin:
        lw $s0, 4($sp)
        lw $ra, 0($sp)
        addi $sp, $sp, 8
        jr  $ra 

# INCLUIR DATOS AL FINAL
.include "inventario.asm"