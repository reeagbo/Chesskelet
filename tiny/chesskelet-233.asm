; '* ChesSkelet-corta-233B-integrada: integrada sobre el fuente inicial cs240.asm.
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
boaath	equ boasth + 1	; Pagina $80 del mapa de ataques blancos; se borra antes de cada recorrido.
piearh	equ $82			; (@johan_koelman) V025 relocated

		org &8100-11	; (@johan_koelman) v012: creboa, creloo erased after 1st run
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
		jr befmov		; Tras crear los peones, pasa al primer dibujo sin entrar aun en la evaluacion.

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; BLACK MOVES
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; black pieces logic ----------------------------------------------------------
						; E stores best valuation, IX stores best move
evaloo					; '* BC=candidata negra; H=$7F al entrar y al terminar cada valoracion.
						; (@johan_koelman) v019, v022: opening heat map starts first
						; shift priority center
evacol					; '* Premio de columna (5B): a-h = 0,1,3,2,2,3,1,0; igual en todas las filas.
		ld a, c			; '* Carga el destino 0rrr0ccc; la valoracion ya no depende del A de entrada.
		rrca			; '* Alinea bits vecinos de la columna para plegar las dos mitades.
		xor c			; '* Combina la columna con su desplazamiento y favorece las columnas interiores.
		and $03			; '* Limita el premio a 0..3, por debajo del peon blanco de valor 5.
		add a, $5C		; '* Base 92 de la version estable; se suma antes de la captura y los ataques.

evatar					; '* Pieza capturada (2B); H ya apunta al tablero $7F.
		ld l, c			; target square
		add a, (hl)		; VALUATION+= target piece

evaato					; source attacked square (6B)
		ld l, b			; source square (B free now)
		ld b, (hl)		; B=source PIECE value
						; L: source square, already set
		inc h			; H(L)= attack board page
		cp (hl)			; (@johan_koelman) v024 source attacked square?
		jr nc, evaatt	; NC: not attacked -> skip adding source piece
						; C : attacked -> do not skip addition
		add a, b		; valuation= ++ source piece

evaatt					; target attacked square (6B)
		ld l, c			; L: target square
		cp (hl)			; (@johan_koelman)V024 target square attacked?
		jr nc, evaski	; NC: not attacked -> skip adding source piece
						; C : attacked -> do not skip subtraction
		sub b			; valuation= -- source piece

evaski					; '* La columna ya esta valorada; sustituye el antiguo termino de fila.
		dec h			; '* Vuelve de la pagina de ataques $80 al tablero $7F para la siguiente candidata.

						; maximum value check and store (5B) ----------------------------------
evamax	cp e			; compare E=current best, A=VALUATION
		jr c, evaend	; C : A <  E: not new best -> skip update
						; NC: A >= E: new best     -> continue and update best
		ld e, a			; update best valuation
		ex (sp), ix		; (@johan_koelman) v002: IX= update best move

						; '* Fin de la candidata y reconocimiento de la frontera de la lista.
evaend	pop bc			; drop current move or old best

						; ----> entry point to the valuation loop
evasta	pop bc			; B: source, C: target
		push bc			; set back for later / repair stack

		bit 3, c		; '* Distingue una candidata del retorno a BASIC sin alterar H ni cargar A.
		jr z, evaloo	; (@johan_koelman) v004:
						; Z,  no stack bottom (moves left) -> loop
						; NZ, stack bottom (no moves left) -> exit

						; collect best move (2B)
evaexi					; '* BC contiene el retorno a BASIC; D=$F0 al acabar el barrido.
		push ix			; push best move to stack
		pop bc			; BC stores best move for later use

; switch sides on every loop (8B) ---------------------------------------------
whomov	ld e, 0			; DE=&F000, turn address, needed in wailoo (glitch by Maksim Korzh)
		ld a, (de)		; read turn
		xor d			; (@johan_koelman) v000: switch turn
		ld (de), a		; save turn
		jr z, aftmov	; if 0, jump to black moves

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; WHITE MOVES
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; read chars from keyboard and stores them -------------------------------------------------------
						; &F000=turn address, &F001-&F004=input string address
whimov					; 4 loops for coords input (2B)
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

; ------------------------------------------------------------------------------------------------
; ------------------------------------------------------------------------------------------------
; BEFORE MOVE
; ------------------------------------------------------------------------------------------------
; ------------------------------------------------------------------------------------------------

befmov					; initialize screen (3B)
		call clescr		; clear screen+set screen mode, ROM routine
						; AF=&005C, BC=&1821, DE=&0000, HL=&4000, IX=&03D4, IY=&5C3A

cleata					; clear attack board (6B)
						; this code overwites creboa and creloo code to help in jmpini
		add hl, hl		; H(L)=&8000, attack board base
cleloo	ld (hl), e		; (HL)=0, clear square
		inc l			; next square
		jr nz, cleloo	; loop until end of the attack board
						; AF=&0050, BC=&1821, DE=&0000, HL=&8000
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
genlis					; read piece from board and then read vector (4B)
						; AF=&385C, BC=&xxxx, DE=&7Exx, HL=&7Fxx
						; SP=$FF40 here, empty stack
		ld a, (hl)		; source piece, to be used as pointer
		or d			; (@johan_koelman) v025:
						; 1) Ab7=1: set b7=1 base     (%10000000)
						; 2) Ab1=1: makes piece black (%00000010)
		ld l, a			; pointer to pointer list
		ld d, (hl)		; VECTOR POINTER

vecloo						; '* Carga el delta; las listas permanecen fijas y la orientacion se resuelve al leer.
			ld l, d			; point at delta
			ld a, (hl)		; read delta
			or a			; delta=0?
			ld l, b			; (@johan_koelman) v017: preset for squctl source square
			jr z, squctl	; loop until read delta=0
vecori		bit 1, (hl)		; '* Consulta el color de la pieza de origen para orientar todos sus vectores.
			jr z, vecset	; '* Las blancas mantienen el vector leido.
			neg				; '* Las negras invierten todos sus vectores, incluido el avance del peon.
vecset		ld e, a			; '* Guarda el delta una vez orientado para el color de origen.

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


colspl								; source color split (5B)
									; source square, already set
					ld a, (hl)		; source piece
					ld l, c			; new TARGET SQ.

									; source square color evaluation (4B)
									; A=source piece
					rra				; (@johan_koelman) v010: Ab1=source piece color
					rra				; 2 x shift right
					jr c, blapie	; C,  black source piece -> jump to black
									; NC, white source piece -> continue to white

whipie								; SOURCE: WHITE PIECE----------------------------------------------
whiata								; mark attacked (5B)
									; opt: only needed with features
									; target square, already set
nowhpw				inc h			; H(L)= attack board page
					dec (hl)		; (@johan_koelman) v026: (HL) becomes <0
					dec h			; H(L)= game board page
					jr posadd		; skip black pieces actions

blapie								; SOURCE: BLACK PIECES --------------------------------------------
					bit 1, (hl)		; (HL)b1: target piece color
					jr nz, posadd	; '* Una amiga bloquea el rayo: limpia el estado antes de invertir el vector.
									; Z:  target square: white piece -> continue

blapaw								; pawn/no pawn decision (3B)
									; (@johan_koelman) v010: test if pawn
					rra				; test Ab2: shift right, A already shifted twice
					jr nc, blaadd	; NC: no pawn -> legal move
									; C : pawn -> skip pawn specials

blaspe								; special pawn moves (5B)
					ld a, (hl)		; A=target piece
					xor e			; + delta
					rra				; Ab0: piece + direction test
					jr c, posadd	; C : illegal pawn move -> next vector
									; NC: legal pawn move   -> continue

blaadd								; add move to legal list (1B)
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

orig_codeend			; '* Final exclusivo: 189 B de codigo; con 44 B de datos iniciales, 233 B.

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
		org (boasth+1)*256	; attacked squares board
