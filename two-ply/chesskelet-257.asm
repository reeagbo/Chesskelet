; '* ChesSkelet-ENSAYO-2niveles-257B-frontera-HL: derivada independiente de la estable de 258 B.
; '* Los comentarios que empiezan por '* identifican codigo nuevo o modificado.
; '* Se completan comentarios vacios del inicial sin marcar sus instrucciones como nuevas.
; '* Se conserva la referencia estable; no incorpora los ensayos de maximo durante la generacion.

; Experimental patch: RLD input conversion for ASCII ranks 1-8.
; --------------------------------------------------------------------------------------------------
; CHESSKELET 							/tseske'let/
; By Alex Garcia (@reeagbo), Johan Koelman (@johan_koelman, Dr Beep)
; Boria Labs 2018-2026
; Huge Thank you: @MstrBlinky, @MrArkannoyed, Maksim Korzh, sn3j
; Developed with ZXSpin, SjASM & Notepad++
; --------------------------------------------------------------------------------------------------
; Compilation with ZXSpin and SjASM (need to remove conditional debug code)
; Run with RANDOMIZE USR 32775
; --------------------------------------------------------------------------------------------------
; debug mode: 0 = no, 1 = yes
debmod	equ 0			; 0: crea la posicion inicial normal; 1: usa el tablero de depuracion definido al final.
; Memory addresses
clescr	equ $0DAF		; 03503d
princr	equ &1FF8		; 08184d
laskey	equ $5C08		; 23560d
; memory micro-paging (256B, typically H register) for simple memory access
boasth	equ $7F			; Pagina $7F del tablero 0x88, los punteros de tipo y las listas de vectores.
boaath	equ boasth + 1	; '* Constante heredada: esta version no utiliza ni borra el mapa de ataques.
piearh	equ $82			; (@johan_koelman) V025 relocated
depth	equ boasth		; '* Desplazamiento $7F del estado $7F7F; LD L,H permite direccionarlo en un byte.

		org $80C0		; '* Inicio de 213 B de codigo; entrada RANDOMIZE USR 32775 conservada.
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; COMMON TASKS
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
		if debmod=0		; Selecciona el bloque de inicializacion correspondiente al modo de depuracion.
creboa					; pawns creation (11B)
						; AF=$0754, BC=$8007, DE=$5CDB, HL=2B2D, IX=$03D4, IY=$5C3A
						; if RANDOMIZE USR 32775: BC=$8007, A=07=bp
		dec b			; (@johan_koelman) v011 #80-1=#7F BC=#7F07
		ld l, d			; in range #5C
		ld h, b			; HL=#7F5C

creloo	inc c			; (Dr. Beep) pre-increment square for black pawns
		ld (bc), a		; write black pawn
		ld (hl), wp		; write white pawn
		inc l			; next square for white pawns (&5C -> &6F)
		cp (hl)			; (Dr. Beep) end of loop condition: find a non-empty square
		jr nc, creloo	; loop through ranks
		endif			; Termina el bloque de ensamblado condicional.

; ------------------------------------------------------------------------------------------------
; ------------------------------------------------------------------------------------------------
; BEFORE MOVE
; ------------------------------------------------------------------------------------------------
; ------------------------------------------------------------------------------------------------

befmov					; initialize screen (3B)
		call clescr		; clear screen+set screen mode, ROM routine
						; AF=&005C, BC=&1821, DE=&0000, HL=&4000, IX=&03D4, IY=&5C3A

cleata					; '* Prepara el recorrido; esta version no necesita un mapa de ataques.
		add hl, hl		; '* CLS dejo HL=$4000; duplica a $8000 para situarse despues del tablero.
		dec hl			; H(L)=&7F=game board page

squloo					; next square, end of rank/board detection (9B)
						; (@johan_koelman) v008: print newline moved up
squctl					; Avanza por el tablero saltando el relleno de la representacion 0x88.
		inc l			; (@johan_koelman) v017: L= square pointer, next square
						; v000: end of board detection
		ld a, l			; v017: A=current square
		and $88			; v023: keep bit 7
						; end of rank -> A=8, else -> A=0

						; end of rank actions (5B)
		add a, l		; (@johan_koelman) v017 add 8 to current square, next rank
		jr c, evasta	; v023 if C flag = (L=128) -> exit loop
		cp l			; v008, v017
		ld b, a			; B= new source square
		call nz, princr	; (@johan_koelman) v008: print <CR>, ROM call

						; loop iteration (3B) ---------------------------------------------------------------------
priski	ld d, piearh	; D(E)= piece array page
		ld l, b			; SOURCE SQUARE, needed on every iteration

; print square ------------------------------------------------------------------------------------
						; print piece (3B)
pripie	ld e, (hl)		; load piece
		ld a, (de)		; load character
		rst 16			; print piece

; generate list of legal moves ------------------------------------------------
genlis					; '* El mismo generador apila las candidatas del padre negro y del hijo blanco.
		ld a, (boasth*256+depth)	; '* Lee el estado $7F7F: $FF para negras; $00 para blancas o dibujo.
		xor e			; '* Combina el estado con el color de la pieza que acaba de dibujarse.
		and 2			; '* Selecciona negras con $FF; blancas y vacios con $00.
		jr nz, squctl	; '* Descarta origenes del otro color antes de leer sus vectores.
		ld a, e			; '* Recupera el codigo de la pieza para consultar el puntero compartido.
		or d			; (@johan_koelman) v025:
						; 1) Ab7=1: set b7=1 base     (%10000000)
						; 2) Ab1=1: makes piece black (%00000010)
		ld l, a			; pointer to pointer list
		ld d, (hl)		; VECTOR POINTER

vecloo						; '* Carga un vector de la lista fija; la mascara de turno determina su orientacion.
			ld l, d			; point at delta
			ld a, (hl)		; read delta
vecori		ld l, h			; '* HL=$7F7F: direcciona la mascara de turno sin cargar una constante.
			xor (hl)		; '* XOR con $FF para negras; con $00 para blancas o dibujo.
			sub (hl)		; '* A=(vector XOR mascara)-mascara: niega las negras y conserva el cero final.
vecend		ld e, a			; '* Guarda el delta orientado sin alterar Z, que identifica el terminador.
			ld l, b			; (@johan_koelman) v017: preset for squctl source square
			jr z, squctl	; '* El cero sigue terminando la lista; SUB sustituye al antiguo OR A.

pawmov		bit 2, (hl)		; '* Z=0 para peon de un sentido; Z=1 para piezas que usan ambos sentidos.
			ex af, af'		; '* Guarda el flag Z del tipo; el A recuperado se sustituye al entrar en tarloo.

subloo			ld c, b			; '* Inicia cada sentido desde el origen; la segunda pasada no repite EX AF.

									; '* Avance y comprobacion de limites 0x88 (7B), incluida la nueva carga de C.
tarloo				ld a, c			; '* Recupera el origen o el ultimo destino antes de sumar el delta.
					add a, e		; TARGET SQ.=target + delta
					ld c, a			; new TARGET SQ.
					and &88			; 0x88, famous OOB check
					jr nz, posadd	; '* Fuera del tablero: pasa por la limpieza para restaurar HL y A antes de invertir.
									; Z,  in board  -> continue


colspl								; '* Filtro comun de ocupacion y color para las candidatas de ambos niveles.
					ld a, (hl)		; source piece
					ld l, c			; new TARGET SQ.
					xor (hl)		; '* Combina los codigos del origen y del destino.
					and 3			; '* Cero=amiga; impar=vacio; par no nulo=enemiga.
					jr z, posadd	; '* Una amiga bloquea: no apila y pasa por la limpieza comun.

blapie								; '* El mismo control de peon se aplica ahora a ambos colores.
					ld l, b			; '* Vuelve al origen para consultar su tipo.
blapaw				bit 2, (hl)		; '* Z=0 para peon; Z=1 para el resto de las piezas.
					ld l, c			; '* Recupera el destino para validar o apilar la candidata.
					jr z, blaadd	; '* Una pieza distinta de peon acepta cualquier destino vacio o enemigo.

blaspe								; '* Valida el avance o captura del peon con el resultado del filtro de color.
					xor e			; + delta
					rra				; Ab0: piece + direction test
					jr nc, posadd	; '* Rechaza avance recto ocupado y diagonal vacia.

blaadd								; '* Apila origen y destino para el consumidor comun de ambos colores.
					push bc			; B=source C=target, place move in stack

posadd								; COMMON AREA -----------------------------------------------------
									; post addition behaviour (5B)
									; HL=target square
					xor a			; (@johan_koelman) vxxx: A=0
					cp (hl)			; target piece=0?
					ld l, b			; (@johan_koelman) v016: HL= source sq., used in tarcol
					jr nz, vecrev	; NZ: piece    -> next vector
									; Z : no piece -> continue

posrad								; '* Radio (4B): ya no carga A; tarloo recupera C al entrar en cada paso.
					bit 3, (hl)		; source piece: radius check
					jr nz, tarloo	; NZ: R>1 -> next target
									; Z : R=1 -> next vector

vecrev							; '* Inversion (2B): todos los caminos llegan con A=0 desde posadd.
				sub e			; A=-E
				ld e, a			; '* E conserva el sentido opuesto; LD no modifica los flags de SUB E.

subexi							; '* Final del sentido (3B): EX AF recupera el flag Z del tipo de pieza.
								; (@johan_koelman) v018: eliminate IXh loop
				ex af, af'		; '* Primera pasada: recupera Z del tipo; guarda Z=0 de SUB E para terminar la segunda.
vecrex			jr z, subloo	; '* Z=1: ejecuta el sentido opuesto de una pieza distinta de peon.

							; vector loop end (3B)
			inc d			; vector loop control
			jr vecloo		; Carga otro vector y vuelve a fijar el flag del tipo de pieza.


; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; BLACK MOVES
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

descend	ld l, h			; '* HL=$7F7F: direcciona el estado en una sola instruccion de un byte.
		push de			; '* Guarda la pieza movida D y la victima E de la candidata del padre.
		push ix			; '* Protege la mejor jugada del padre: el hijo tambien utiliza IX.
		push bc			; '* Guarda las coordenadas del padre sin modificar C.
		push hl			; '* HL=$7F7F: apila una frontera separada; no necesita SET/RES 7,C.
		ld (hl), a		; '* A=0 desde AND C: escribe el estado blanco sin inmediato.
restart	jr befmov		; '* Reinicio compartido y cercano: dibuja y genera con el nuevo estado.

; '* AND C dejo carry=0; el bit 6 de B distingue la frontera $7F7F del retorno a ROM.
listend	bit 6, b		; '* B=$7F en la frontera HL; un retorno a la ROM tiene B<=$3F.
		jr z, rootend	; '* Bit 6 de B a cero: se ha alcanzado el retorno de la lista raiz.
		pop bc			; '* Retira las coordenadas originales situadas debajo de la frontera $7F7F.
evacol	ld a, c			; '* Copia el destino negro original, recuperado antes de calcular el premio.
		rrca			; '* Alinea bits vecinos de la columna del destino negro.
		xor c			; '* Pliega ambas mitades para favorecer las columnas interiores.
		and $03			; '* Premio a-h: 0,1,3,2,2,3,1,0; solo se valora el destino de la raiz.
		scf				; '* Fija carry=1 para conservar exactamente la base 126 de la referencia.
		sbc a, e		; '* Obtiene premio-maximo del hijo-1; el resto del ascenso suma victima y $7F.

; '* La frontera ya devolvio BC: el resto del contexto sigue debajo en la pila.
ascend					; '* C ya es el destino original: no se ha marcado ningun bit de la jugada.
		pop ix			; '* Restaura la mejor jugada que el padre tenia antes de evaluar al hijo.
		pop de			; '* Recupera D=pieza movida y E=victima blanca de la candidata del padre.
		add a, e		; '* Suma la victima blanca al valor premio-maximo del hijo-1.
		add a, h		; '* Suma $7F: score=126+victima blanca-maximo del hijo+premio de columna negro.

; '* Ambos niveles deshacen la candidata antes de comparar su puntuacion.
unmake	ld l, c			; '* HL apunta al destino que se debe restaurar.
		ld (hl), e		; '* Repone la pieza capturada, o cero si el destino estaba vacio.
		ld l, b			; '* HL apunta al origen que se habia vaciado al aplicar la candidata.
		ld (hl), d		; '* Devuelve la pieza movida a su casilla de origen.
scored	pop de			; '* Recupera en E el mejor score previo del nivel actual.
		cp e			; '* Compara el nuevo score A con el mejor guardado E.
		jr c, evasta	; '* Si empeora el resultado, consume otra candidata sin cambiar la mejor.
		ld e, a			; '* Guarda el nuevo mejor score; tambien acepta los empates heredados.
		push bc			; '* Usa la pila para transferir las coordenadas de esta candidata a IX.
		pop ix			; '* IX conserva la mejor jugada elegida en este nivel.

; '* Cada palabra pendiente es una jugada valida o una frontera de lista.
evasta	pop bc			; '* Extrae origen/destino, padre marcado o retorno original a BASIC.
		ld a, $88		; '* Casilla: 0; frontera $7F7F y retorno BASIC: $08; BIT 6,B los distingue.
		and c			; '* Cero para candidata; $08 para frontera HL o retorno a BASIC.
		jr nz, listend	; '* Un destino marcado termina esta lista y selecciona su continuacion.
evaloo	push de			; '* Salva el mejor score de este nivel antes de aplicar otra candidata.
		ld l, b			; '* HL apunta a la casilla de origen de la candidata.
		ld d, (hl)		; '* D conserva la pieza que va a moverse, incluido su bit de color.
		ld (hl), a		; '* A=0 desde AND C: vacia la casilla de origen.
		ld l, c			; '* HL pasa al destino de la candidata.
		ld e, (hl)		; '* E conserva la victima, o cero si el destino estaba vacio.
		ld (hl), d		; '* Coloca la pieza movida en el destino: la candidata queda aplicada.
made	bit 1, d		; '* El color de D identifica padre negro o respuesta blanca sin leer el estado.
		jr nz, descend	; '* Una candidata negra baja al nivel de respuestas humanas.
		ld a, e			; '* Una respuesta blanca vale el codigo de la pieza negra capturada.
		jr unmake		; '* La hoja usa el mismo bloque de deshacer y comparar que el padre.

; '* Solo al acabar la raiz se cambia de fase entre dibujo, teclado y busqueda.
rootend	push bc			; '* Repone el retorno original a BASIC que se extrajo al terminar la lista.
		ld l, h			; '* HL=$7F7F: apunta al byte de estado que se va a normalizar.
evaexi	ld a, d			; '* D=$82 en raiz negra, $F0 en dibujo; BIT dejo N=0,H=1,C=0.
		daa				; '* Con H=1: $82 pasa a $88 sin carry; $F0 pasa a $56 con carry.
		sbc a, a		; '* Busqueda -> $00; dibujo -> $FF, con Z actualizado para el teclado.
		ld (hl), a		; '* Guarda la fase siguiente; el teclado ya recibe el estado negro preparado.
		jr nz, whimov	; '* Si A=$FF, termino el dibujo; la fase negra ya esta preparada para despues del teclado.
		or e			; '* Con A=0, carga el mejor score y activa Z cuando no existe candidata.
		ret z			; '* Una lista negra vacia retorna a BASIC con la pila ya restaurada.
		push ix			; '* Transfiere a la pila las coordenadas de la mejor candidata negra.
		pop bc			; '* B=origen y C=destino de la jugada que se aplicara de forma real.
		jr aftmov		; '* Ejecuta la mejor jugada negra con estado cero para dibujar despues.

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; WHITE MOVES
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; read chars from keyboard and stores them -------------------------------------------------------
; '* $7F7F=estado de busqueda; $F001..$F004=buffer de las coordenadas humanas.
whimov					; '* El dibujo dejo D=$F0; prepara el buffer para cuatro coordenadas.
		ld e, 0			; '* Normaliza DE=$F000; el estado negro $FF ya quedo preparado al terminar el dibujo.
						; DE=&F000 here
		ld b, &04		; loop, key read
realoo					; '* Lectura de teclado mediante KEY_INPUT; no necesita apuntar a LAST_K.
wailoo	call $10A8		; '* ROM KEY_INPUT: A=tecla y carry=1 si hay un caracter disponible.
		jr nc, wailoo	; '* Repite hasta disponer de un caracter, incluida una tecla pendiente.

savkey					; save pressed key (&xx01-&xx05) and print it (5B)
		inc de			; (@MstrBlinky) next char
		ld (de), a		; save char in string
		rst 16			; print it
		djnz realoo		; loop (&F001-&F004)

; translate coords to square (13B) ---------------------------------------------------------------
tramov	ex de, hl		; (@MstrBlinky) HL: end of input string
traloo	ld a, $24		; Prepara los nibbles para la conversion de fila ASCII ya usada en el inicial.
		rld				; Fila ASCII 1..8: deja A=$23 y (HL)=fila*16+4.
		sub (hl)		; rank (0-7) in high nibble
		dec hl			; (@MstrBlinky) run backwards through string
		add a, (hl)		; + column-char

		ld c, b			; slide results through B and C
		ld b, a			; at end of 2nd loop everything is in place

		dec l			; (@MstrBlinky) beginning of input string?
		jr nz, traloo	; loop (&F004..&F001)
						; HL=&F000
		ld h, d			; '* D=$7F desde EX DE,HL; restaura la pagina solo tras convertir la jugada humana.

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; AFTER MOVE
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; move piece ------------------------------------------------------------------
						; inputs: B: source square, C: target square
aftmov					; '* Lee el origen (4B); las negras llegan con H=$7F y el teclado ya lo ha restaurado.
		ld l, b			; source square
		ld d, (hl)		; D: get source piece
		xor a			; (@johan_koelman) v018: A=0
		ld (hl), a		; (@johan_koelman) v018: source piece, clear

aftdes					; write target square with source piece (1B)
		ld l, c			; (H)L: target square

chkmat					; checkmate with exit (3B), board is not updated in screen
		bit 6, (hl)		; check (HL)b6 for king
		ret nz			; (@johan_koelman) v018: NZ,  b6=1 -> king captured: exit
						; Z ,  b6=0 -> continue

						; write target (1B)
aftnok	ld (hl), d		; write target square
		jr restart		; '* Reutiliza el salto que inicia el dibujo o la generacion de la fase siguiente.

codeend					; '* Final exclusivo: 213 B de codigo + 44 B de datos = 257 B.

; -------------------------------------------------------------------------------------------------
; piece values
; Bit	Meaning		Field meaning
; b0 	O, Occupied 	1: non-empty square	0: empty square
; b1	C, Color 	1: black 		0: white
; b2	P, Pawn 	1: pawn 		0: other piece		Piece value b0
; b3	R, Radius 	1: >1 hop(B,R,Q) 	0: 1 hop(P,N,K)		Piece value b1
; b4	V, Value b2							Piece value b2
; b5	V, Value b3							Piece value b3
; b6	K, King		1: king			0: other piece 		Piece value b4
; b7	0		not used. reason is to avoid overflow during valuation
						; 0 KVVRP CO
wp		equ $05			; 0 00001 01
wn		equ $11			; 0 00100 01
wb		equ $19			; 0 00110 01
wr		equ $29			; 0 01010 01
wq		equ $39			; 0 01110 01
wk		equ $41			; 0 10000 01
						; 0 KVVRP CO
bp		equ $07			; 0 00001 11
bn		equ $13			; 0 00100 11
bb		equ $1B			; 0 00110 11
br		equ $2B			; 0 01010 11
bq		equ $3B			; 0 01110 11
bk		equ $43			; 0 10000 11

; -------------------------------------------------------------------------------------------------
; DATA --------------------------------------------------------------------------------------------
; -------------------------------------------------------------------------------------------------

; Memory page I -----------------------------------------------------------------------------------
		org (piearh)*256	; Casilla de caracter vacio en $8200.
		defb '.'		; ??? removable
		org (piearh)*256 + bp	; Casilla de simbolo en $8200+bp, indexada por el codigo de pieza.
		defm 'p'		; change these chars to get any language
		org (piearh)*256 + bn	; Casilla de simbolo en $8200+bn, indexada por el codigo de pieza.
		defb 'n'		; Simbolo del caballo negro; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + bb	; Casilla de simbolo en $8200+bb, indexada por el codigo de pieza.
		defb 'b'		; Simbolo del alfil negro; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + br	; Casilla de simbolo en $8200+br, indexada por el codigo de pieza.
		defb 'r'		; Simbolo de la torre negra; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + bq	; Casilla de simbolo en $8200+bq, indexada por el codigo de pieza.
		defb 'q'		; Simbolo de la dama negra; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + bk	; Casilla de simbolo en $8200+bk, indexada por el codigo de pieza.
		defb 'k'		; Simbolo del rey negro; la salida ROM interviene en el contrato de AF alternativo.

		org (piearh)*256 + wp	; Casilla de simbolo en $8200+wp, indexada por el codigo de pieza.
		defm 'P'		; Simbolo del peon negro; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + wn	; Casilla de simbolo en $8200+wn, indexada por el codigo de pieza.
		defb 'N'		; Simbolo del caballo negro; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + wb	; Casilla de simbolo en $8200+wb, indexada por el codigo de pieza.
		defb 'B'		; Simbolo del alfil negro; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + wr	; Casilla de simbolo en $8200+wr, indexada por el codigo de pieza.
		defb 'R'		; Simbolo de la torre negra; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + wq	; Casilla de simbolo en $8200+wq, indexada por el codigo de pieza.
		defb 'Q'		; Simbolo de la dama negra; la salida ROM interviene en el contrato de AF alternativo.
		org (piearh)*256 + wk	; Casilla de simbolo en $8200+wk, indexada por el codigo de pieza.
		defb 'K'		; Simbolo del rey negro; la salida ROM interviene en el contrato de AF alternativo.

; Memory page II ----------------------------------------------------------------------------------
		if debmod=1		; debugging board
		org boasth*256	; Fila 8 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
boasta	defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.
		org boasth*256+$10	; Fila 7 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.
		org boasth*256+$20	; Fila 6 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.
		org boasth*256+$30	; Fila 5 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.
		org boasth*256+$40	; Fila 4 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.
		org boasth*256+$50	; Fila 3 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.
		org boasth*256+$60	; Fila 2 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.
		org boasth*256+$70	; Fila 1 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb 00, 00, 00, 00, 00, 00, 00, 00	; Ocho casillas vacias del tablero de depuracion.

		else			; initial game board
		org boasth*256+$00	; Fila 8 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
boasta	defb br, bn, bb, bq, bk, bb, bn, br	; Black pieces in initial order.
						; org boasth*256+$10
						; defb bp, bp, bp, bp, bp, bp, bp, bp
						; org boasth*256+$60
						; defb wp, wp, wp, wp, wp, wp, wp, wp
		org boasth*256+$70	; Fila 1 en la pagina $7F; cada fila valida ocupa ocho bytes antes del relleno.
		defb wr, wn, wb, wq, wk, wb, wn, wr	; Piezas blancas iniciales de a1 a h1; los peones se crean al arrancar.
		endif			; Termina el bloque de ensamblado condicional.

; pointers to vectors (15B) ----------------------------------------------------------------------

						; org boasth*256+&80+02	; empty space
						; defb	$F0	; (@johan_koelman) v013: overlapped with rook vectors below
		org boasth*256+&80+bp	; pawn
		defb $F3		; $F3: el peon comienza en el delta vertical de la lista compartida.
		org boasth*256+&80+bn	; knight
		defb $BA		; $BA: comienzo de los cuatro saltos almacenados del caballo.
		org boasth*256+&80+bb	; bishop
		defb $F4		; $F4: el alfil comienza en las dos diagonales de la lista compartida.
		org boasth*256+&80+br	; rook
		defb $82		; $82: comienzo de los deltas vertical y horizontal de la torre.
						; org boasth*256+&80+bq	; queen
						; defb	$F2	; (@johan_koelman) v014: overlapped with knight vectors below
		org boasth*256+&80+bk	; king
		defb $F2		; $F2: rey y dama comparten los cuatro deltas; su bit de radio los distingue.

veclis					; vectors describing piece moves
		org boasth*256+&82	; Situa los datos en la direccion fija indicada dentro de su pagina.
		defb $F0, $01	; R
		org boasth*256+&BA	; Situa los datos en la direccion fija indicada dentro de su pagina.
		defb &E1, &F2, &12, &21	; N
		org boasth*256+&F2	; Situa los datos en la direccion fija indicada dentro de su pagina.
		defb &FF, &F0, &F1, &EF	; Q/K(+0), P(+1), B(+2)

; Memory page III --------------------------------------------------------------------------------
		org (boasth+1)*256	; '* Direccion historica $8000; este ORG no emite datos ni crea un mapa de ataques.
