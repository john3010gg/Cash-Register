# ==============================================================
# ARCHIVO: inventario.asm
# DESCRIPCION: Base de datos de productos simulada.
# FORMATO: UPC (word), Stock (word), Dolares (word), Centavos (word), Nombre (asciiz)
# Alineación de 2^5 = 32 bytes por bloque[cite: 46, 47, 48].
# ==============================================================

.data
.align 5  # Alineación inicial para asegurar bloques de 32 bytes

# --- PRODUCTO 1 ---
P001:   .word 1234          # UPC
        .word 50            # Stock inicial
        .word 0             # Precio: Dolares
        .word 75            # Precio: Centavos
        .asciiz "Jugo Manzana"
        .align 5            # Relleno para completar 32 bytes

# --- PRODUCTO 2 ---
P002:   .word 5656          # UPC
        .word 100           # Stock inicial
        .word 1             # Precio: Dolares
        .word 23            # Precio: Centavos
        .asciiz "Galletas Soda"
        .align 5

# --- PRODUCTO 3 ---
P003:   .word 1111          # UPC
        .word 30            # Stock inicial
        .word 5             # Precio: Dolares
        .word 0             # Precio: Centavos
        .asciiz "Leche 0.5L"
        .align 5

# MARCADOR DE FINAL DE INVENTARIO
# Usamos un UPC 0 o -1 para saber cuándo detener la búsqueda
P_END:  .word -1