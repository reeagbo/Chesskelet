; --------------------------------------------------------------------------------------------------
; CHESSKELET 							/tseske'let/
; 	By Alex Garcia (@reeagbo), Johan Koelman (@johan_koelman, Dr Beep)
;	Boria Labs 2018-2026
;	Huge Thank you: @MstrBlinky, @MrArkannoyed, Maksim Korzh, sn3j
; 	Developed with ZXSpin, SjASM & Notepad++
; --------------------------------------------------------------------------------------------------
; L2 native: s2.030 / cs240 plus the l1.103 feature blocks.
; Run with RANDOMIZE USR 32775
; --------------------------------------------------------------------------------------------------
; debug mode: 0 = no, 1 = yes
debmod	equ	0
; Memory addresses
clescr	equ	$0DAF		; 03503d
princr	equ 	&1FF8		; 08184d
laskey	equ	$5C08		; 23560d
; memory micro-paging (256B, typically H register) for simple memory access
boasth	equ	$7F
boaath	equ	boasth + 1
piearh	equ	$82		; (@johan_koelman) V025 relocated

	org 	&8100-11	; (@johan_koelman) v012: creboa, creloo erased after 1st run
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; COMMON TASKS
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
if debmod=0
creboa	; pawns creation (11B)
				; AF=$0754, BC=$8007, DE=$5CDB, HL=2B2D, IX=$03D4, IY=$5C3A
				; if RANDOMIZE USR 32775: BC=$8007, A=07=bp
	dec b			; (@johan_koelman) v011 #80-1=#7F BC=#7F07		
	ld l, d			; 		   in range #5C
	ld h, b			; 		   HL=#7F5C
	
creloo	inc c			; (Dr. Beep) pre-increment square for black pawns
	ld (bc), a		; write black pawn
	ld (hl), wp		; write white pawn
	inc l			; next square for white pawns (&5C -> &6F)
	cp (hl)			; (Dr. Beep) end of loop condition: find a non-empty square
	jr nc, creloo		; loop through ranks
endif
	jp befmov
        org $8300

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; BLACK MOVES
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; black pieces logic ----------------------------------------------------------
	; E stores best valuation, IX stores best move
evaloo 				; BC=candidate move, HL=&5C08 (laskey)
				; (@johan_koelman) v019, v022: opening heat map starts first
				; shift priority center
evacol	; heat map I: target square column (5B)
	ld a,c
        add a,3			; VALUATION= C+3
	and $05			; VALUATION= 00000c0c = column weight
	add a, h		; (@johan_koelman) v018 VALUATION+= $5C (allows king bit b7)

evatar	; target piece (6B)
	ld h, boasth		; H(L)=game board page
	ld l, c			; target square
	add a, (hl)		; VALUATION+= target piece
	
evaato	; source attacked square (6B)
	ld l, b			; source square (B free now)
	ld b, (hl)		; B=source PIECE value
				; L: source square, already set
	inc h			; H(L)= attack board page
	cp (hl)			; (@johan_koelman) v024 source attacked square?
	jr nc, evaatt		; NC: not attacked -> skip adding source piece
				; C : attacked -> do not skip addition
	add a, b		; valuation= ++ source piece

evaatt	; target attacked square (6B)
	ld l, c			; L: target square
	cp (hl)			; (@johan_koelman)V024 target square attacked?
	jr nc, evaski		; NC: not attacked -> skip adding source piece
				; C : attacked -> do not skip subtraction
	sub b			; valuation= -- source piece

evaski
 ; target square valuation (9B) -----------------------------------------------
evarnk				; HL= 10000000 0rrr0ccc
	add hl, hl		; shifts left towards H, x1
	add hl, hl		; x2
	add hl, hl		; x3
				; HL= 000000rr r0ccc000, partly keep rank in H
	add hl, hl		; Full rank weight, as in l1.103.
	
	add a, h		; valuation= col weight + rank weight

	; maximum value check and store (5B) ----------------------------------
evamax	cp e			; compare E=current best, A=VALUATION
	jr c, evaend		; C : A <  E: not new best -> skip update
				; NC: A >= E: new best     -> continue and update best
	ld e, a			; update best valuation
	ex (sp), ix		; (@johan_koelman) v002: IX= update best move
	
	; end of move loop (9B)
evaend	pop bc			; drop current move or old best

	;----> entry point to the valuation loop
evasta	pop bc			; B: source, C: target
	push bc			; set back for later / repair stack

	ld hl, laskey		; (@johan_koelman) v018: set: valuation (if loop), key read (if exit)
	ld a, l			; (@johan_koelman) v022: A=8
	and c			; test Cb3, when on board A now 0 TODO
	jr z, evaloo		; (@johan_koelman) v004:
				; Z,  no stack bottom (moves left) -> loop
				; NZ, stack bottom (no moves left) -> exit

	; collect best move (2B)
evaexi				; BC=&2B2C, D=&F0 here
	push ix			; push best move to stack
	pop bc			; BC stores best move for later use

; switch sides on every loop (8B) ---------------------------------------------
whomov 	ld e, 0			; DE=&F000, turn address, needed in wailoo (glitch by Maksim Korzh)
	ld a, (de)		; read turn
	xor d			; (@johan_koelman) v000: switch turn 
	ld (de), a		; save turn
	jr z, aftmov		; if 0, jump to black moves

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; WHITE MOVES
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; read chars from keyboard and stores them -------------------------------------------------------
				; &F000=turn address, &F001-&F004=input string address
whimov	; 4 loops for coords input (2B)				
				; DE=&F000 here
	ld b, &04		; loop, key read
realoo	; read from keyboard (5B)
	xor a			; A=0
	ld (hl), a		; reset LASTKEY, two birds with 1 stone

wailoo 	or (hl) 		; A=latest value of LASTKEY.
	jr z, wailoo 		; loop until a key is pressed.

savkey	; save pressed key (&xx01-&xx05) and print it (5B)
	inc de			; (@MstrBlinky) next char
	ld (de), a		; save char in string
	rst 16			; print it
	djnz realoo		; loop (&F001-&F004)

; translate coords to square (13B) ---------------------------------------------------------------
tramov	ex de, hl		; (@MstrBlinky) HL: end of input string
traloo ld a,$24
 rld
				; -'a' used to pre-adjust column character
	sub (hl)		; rank (0-7) in high nibble
	dec hl			; (@MstrBlinky) run backwards through string
	add a, (hl)		; + column-char

	ld c, b			; slide results through B and C
	ld b, a			; at end of 2nd loop everything is in place

	dec l			; (@MstrBlinky) beginning of input string?
	jr nz, traloo		; loop (&F004..&F001)
				; HL=&F000

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; AFTER MOVE
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; move piece ------------------------------------------------------------------
				; inputs: B: source square, C: target square
        ld e,l
aftmov  ld h,boasth
        ld l,b
        ld d,(hl)

; Original long castling arithmetic, including its permissive input semantics.
casroo
	ld a, d
	add a, b
	sub c
caslon	cp wk+$74-$72
	jr nz, cassho
	dec l
	ld (hl), wr
	ld l, $70
cassho	cp wk+$74-$76
	jr nz, casroe
	inc l
	ld (hl), wr
	ld l, $77
casroe	ld (hl), e

; Automatic promotion to queen. A is shared by the two colours and en passant.
propaw
	ld a, b
	and %01110000
	add a, d
	cp wp + $10
	jr nz, proexw
	ld d, wq
proexw
propab
	cp bp + $60
	jr nz, proexb
	ld d, bq
proexb

; Original white en passant handling.
paspaw
	cp wp + $30
	jr nz, pasexi
	ld a, b
	sub c
	rra
	jr nc, pasexi
	ld a, c
	add a, $10
	ld l, a
	ld (hl), e
pasexi

aftdes	; write target square with source piece (1B)
	ld l, c			; (H)L: target square

chkmat 	; checkmate with exit (3B), board is not updated in screen
	bit 6, (hl)		; check (HL)b6 for king
	ret nz			; (@johan_koelman) v018: NZ,  b6=1 -> king captured: exit
				;			 Z ,  b6=0 -> continue
				
	; write target (1B)
aftnok	ld (hl), d		; write target square

; ------------------------------------------------------------------------------------------------
; ------------------------------------------------------------------------------------------------
; 				BEFORE MOVE
; ------------------------------------------------------------------------------------------------
; ------------------------------------------------------------------------------------------------

befmov	;initialize screen (3B)
	call clescr		; clear screen+set screen mode, ROM routine
				; AF=&005C, BC=&1821, DE=&0000, HL=&4000, IX=&03D4, IY=&5C3A
	
cleata	; clear attack board (6B)
				; this code overwites creboa and creloo code to help in jmpini
	add hl, hl		; H(L)=&8000, attack board base
cleloo	ld (hl), e		; (HL)=0, clear square
	inc l			; next square
	jr nz, cleloo		; loop until end of the attack board
				; AF=&0050, BC=&1821, DE=&0000, HL=&8000
	dec hl			; H(L)=&7F=game board page

squloo ; next square, end of rank/board detection (9B)
				; (@johan_koelman) v008: print newline moved up
squctl
	inc l			; (@johan_koelman) v017: L= square pointer, next square
				; 		   v000: end of board detection
 	ld a, l			; 		   v017: A=current square
	and $88			; 		   v023: keep bit 7
				; 		   end of rank -> A=8, else -> A=0
	
	; end of rank actions (5B)
	add a, l		; (@johan_koelman) v017 add 8 to current square, next rank
	jr c, evasta		; 		   v023 if C flag = (L=128) -> exit loop
	cp l			; 		   v008, v017
	ld b, a			; B= new source square
	jr z, priski
        call princr
        inc ixl		; (@johan_koelman) v008: print <CR>, ROM call

	; loop iteration (3B) ---------------------------------------------------------------------
priski	ld d, piearh		; D(E)= piece array page
 	ld l, b			; SOURCE SQUARE, needed on every iteration

; print square ------------------------------------------------------------------------------------
	; print piece (3B)
prisqu
	ld a, $13
	rst 16
	ld a, ixl
	inc ixl
	and %00000001
	rst 16
pripie	ld e, (hl)		; load piece
	ld a, (de)		; load character
	rst 16			; print piece

; generate list of legal moves ------------------------------------------------
genlis	; read piece from board and then read vector (4B)
				; AF=&385C, BC=&xxxx, DE=&7Exx, HL=&7Fxx
				; SP=$FF40 here, empty stack
	ld a, (hl)		; source piece, to be used as pointer
	or d			; (@johan_koelman) v025:
				; 	1) Ab7=1: set b7=1 base     (%10000000)
				; 	2) Ab1=1: makes piece black (%00000010)
	ld l, a			; pointer to pointer list
	ld d, (hl)		; VECTOR POINTER	

vecloo		; load delta and prepare loop (9B)		
		ld l, d			; point at delta
		ld a, (hl)		; read delta
		ld e, a			; DELTA
		or a			; delta=0?
		ld l, b			; (@johan_koelman) v017: preset for squctl source square
		jr z, squctl		; loop until read delta=0
					; Case: empty square (0=0): next vector

pawmov          ld a,(hl)       ; Piece code at the source square
                sub bp          ; White pawn: FE, black pawn: 00, others: 0A..3C
                jr nz,subloo    ; FE gives one direction; other pieces get two
                sub e           ; Black pawn: A=0, reverse the stored delta
                ld e,a
                ld a,h          ; H=7F: SUB H ends the loop after one direction

subloo			ex af, af'	; (@johan_koelman) v018: save A (<127)
			ld a, b		; (@johan_koelman) v017: TARGET SQUARE: start square

				; prepare OOB (Out of Board) - 0x88 check (6B)			
tarloo				add a, e	; TARGET SQ.=target + delta
				ld c, a		; new TARGET SQ.
				and &88		; 0x88, famous OOB check
				jr nz, vecrev	; NZ, out board -> next vector
						; Z,  in board  -> continue


colspl  ld a,(hl)
        rrca
        rrca
        ld l,c
        jr c,blapie

; Rotated white pawn is $41. Only its forward delta (-16) gives $31.
whipie  add a,e
        cp $31
        jr z,vecrev

whiata				; mark attacked (5B)
						; opt: only needed with features
						; target square, already set
nowhpw				inc h		; H(L)= attack board page
				dec (hl) 	; (@johan_koelman) v026: (HL) becomes <0
				dec h		; H(L)= game board page
				jr posadd	; skip black pieces actions

blapie				; SOURCE: BLACK PIECES --------------------------------------------
				bit 1, (hl)	; (HL)b1: target piece color
				jr nz, vecrev	; NZ: target square: black piece -> skip actions
						; Z:  target square: white piece -> continue
										
blapaw				; pawn/no pawn decision (3B)
						; (@johan_koelman) v010: test if pawn	
				rra		; test Ab2: shift right, A already shifted twice	
				jr nc, blaadd	; NC: no pawn -> legal move
						; C : pawn -> skip pawn specials

blaspe				; special pawn moves (5B)
				ld a, (hl)	; A=target piece
				xor e		; + delta
				rra		; Ab0: piece + direction test 
				jr c, vecrev	; C : illegal pawn move -> next vector
						; NC: legal pawn move   -> continue

blaadd				; add move to legal list (1B)
				push bc		; B=source C=target, place move in stack

posadd				; COMMON AREA -----------------------------------------------------
				; post addition behaviour (5B) 
						; HL=target square
				xor a		; (@johan_koelman) vxxx: A=0
				cp (hl)		; 		   target piece=0?
				ld l, b		; (@johan_koelman) v016: HL= source sq., used in tarcol
				jr nz, vecrev	; NZ: piece    -> next vector
						; Z : no piece -> continue
						
posrad  ld a,c
        and $70
        add a,(hl)
        cp bp+$20
        ld a,c
        jr z,tarloo
        bit 3,(hl)
        jr nz,tarloo

vecrev			; reverse vector (3B) -----------------------------------------------------
			xor a			; A=0 (from WikiTI)
			sub e			; A=-E
			ld e, a			; E=-E, 2nd time E>0 due to altered vector swap A'

subexi			; sub-vector loop end (4B)
						; (@johan_koelman) v018: eliminate IXh loop
			ex af, af'		; recover A before loop iteration
vecrex			sub h			; H=&7f (A<&7f needed)
			jr c, subloo		; (2..1)

		; vector loop end (3B)
		inc d			; vector loop control
		jr vecloo		; 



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
wp	equ	$05	; 0 00001 01
wn	equ	$11	; 0 00100 01
wb	equ	$19	; 0 00110 01
wr	equ	$29	; 0 01010 01
wq	equ	$39	; 0 01110 01
wk	equ	$41	; 0 10000 01
			; 0 KVVRP CO
bp	equ	$07	; 0 00001 11
bn	equ	$13	; 0 00100 11
bb	equ	$1B	; 0 00110 11
br	equ	$2B	; 0 01010 11
bq	equ	$3B	; 0 01110 11
bk	equ	$43	; 0 10000 11

; -------------------------------------------------------------------------------------------------
; DATA --------------------------------------------------------------------------------------------
; -------------------------------------------------------------------------------------------------

; Memory page I -----------------------------------------------------------------------------------
org (piearh)*256 ;
defb ' ' ; ??? removable
org (piearh)*256 + bp
defm 'p' ; change these chars to get any language
org (piearh)*256 + bn
defb 'n' ;
org (piearh)*256 + bb
defb 'b' ;
org (piearh)*256 + br
defb 'r' ;
org (piearh)*256 + bq
defb 'q' ;
org (piearh)*256 + bk
defb 'k' ;

org (piearh)*256 + wp
defm 'P' ;
org (piearh)*256 + wn
defb 'N' ;
org (piearh)*256 + wb
defb 'B' ;
org (piearh)*256 + wr
defb 'R' ;
org (piearh)*256 + wq
defb 'Q' ;
org (piearh)*256 + wk
defb 'K' ;

; Memory page II ----------------------------------------------------------------------------------
if debmod=1			; debugging board
	 org boasth*256	
boasta		defb 00, 00, 00, 00, 00, 00, 00, 00
	 org boasth*256+$10
		defb 00, 00, 00, 00, 00, 00, 00, 00
	 org boasth*256+$20
		defb 00, 00, 00, 00, 00, 00, 00, 00
	 org boasth*256+$30
		defb 00, 00, 00, 00, 00, 00, 00, 00
	 org boasth*256+$40
		defb 00, 00, 00, 00, 00, 00, 00, 00
	 org boasth*256+$50
		defb 00, 00, 00, 00, 00, 00, 00, 00
	 org boasth*256+$60
		defb 00, 00, 00, 00, 00, 00, 00, 00
	 org boasth*256+$70
		defb 00, 00, 00, 00, 00, 00, 00, 00
		
else				; initial game board
	 org boasth*256+$00
boasta		defb br, bn, bb, bq, bk, bb, bn, br
; org boasth*256+$10
;		defb bp, bp, bp, bp, bp, bp, bp, bp
; org boasth*256+$60
;		defb wp, wp, wp, wp, wp, wp, wp, wp
 org boasth*256+$70
		defb wr, wn, wb, wq, wk, wb, wn, wr
endif

; pointers to vectors (15B) ----------------------------------------------------------------------

;	org boasth*256+&80+02	; empty space
;		defb	$F0	; (@johan_koelman) v013: overlapped with rook vectors below
	org boasth*256+&80+bp	; pawn
		defb	$F3	; 
	org boasth*256+&80+bn	; knight
		defb	$BA	; 
	org boasth*256+&80+bb	; bishop
		defb	$F4	; 
	org boasth*256+&80+br	; rook
		defb	$82	; 
;	org boasth*256+&80+bq	; queen
;		defb	$F2	; (@johan_koelman) v014: overlapped with knight vectors below
	org boasth*256+&80+bk	; king
		defb	$F2	; 

veclis				; vectors describing piece moves
	org boasth*256+&82	
		defb	$F0, $01		; R
	org boasth*256+&BA	
		defb	&E1, &F2, &12, &21	; N
	org boasth*256+&F2	
		defb	&FF, &F0, &F1, &EF 	; Q/K(+0), P(+1), B(+2)

; Memory page III --------------------------------------------------------------------------------
	org (boasth+1)*256		; attacked squares board
