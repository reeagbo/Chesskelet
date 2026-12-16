; -----------------------------------------------------------------------------
; CHESSKELET 							/tseske'let/
; 	Alex Garcia (@reeagbo), Boria Labs 2018-2026
;	Huge Thank you: @MstrBlinky, @johan_koelman, @MrArkannoyed, 
;			Maksim Korzh, sn3j, Dr. Beep !!!
; 	Developed with ZXSpin & Notepad++
; -----------------------------------------------------------------------------
; Compilation with ZXSpin (all versions) and SpectNetIde (not all versions)
; Run with RANDOMIZE USR 39943
; -----------------------------------------------------------------------------
; debug mode: 0 = no, 1 = yes
	debmod	equ	0
; Memory addresses
	clescr	equ	$0DAF	; 03503d
	laskey	equ	$5C08	; 23560d
; memory micro-paging (256B, typically H register) for simple memory access
	piearh	equ	boasth - 1	
	boasth	equ	$7F
	boaath	equ	boasth + 1

org 40000			; code starts here
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; 				COMMON TASKS 
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
creboa	; pawns creation (12B)
				; AF=$0754, BC=$xx07, DE=$5CDB, HL=2B2D, IX=$03D4, IY=$5C3A
				; if RANDOMIZE USR 39943: BC= $9C07, A= 07= bp
				; 
	ld hl, boasth*256+$58	; HL= &7F58
	ld b, h			; BC= $7F07
	
creloo	inc c			; (Dr. Beep) pre-increment square for black pawns
	ld (bc), a		; write black pawn
	ld (hl), wp		; write white pawn
	inc l			; next square for white pawns (&58 -> &6F) 
	cp (hl)			; (Dr. Beep) end of loop condition: find a non-empty square
	jr nc, creloo		; loop through ranks

befmov	;initialize screen (4B)
 				; AF=&07BB, BC=&7F1F, DE=&5CDB, HL=7F70, IX=&03D4, IY=&5C3A
	call clescr		; clear screen+set screen mode, ROM routine
				; AF=&005C, BC=&1821, DE=&0000, HL=&4000, IX=&03D4, IY=&5C3A
	ld b, a			; B=0, square count
	
cleata	; clear attack board (6B)
	add hl, hl		; H(L)= attack board base
cleloo	dec l			; count down, decrease first ok
	ld (hl), e		; target square, clear (HL)=0
	jr nz, cleloo		; repeat until L=0
	dec h			; H(L)= game board page	

squloo	; loop iteration (3B) -------------------------------------------------
	ld d, piearh		; D(E)= piece array page
 	ld l, b			; SOURCE SQUARE, needed on every iteration
	
; print square ----------------------------------------------------------------
prisqu	; opt: print colored squares (10B)
	ld a, $13		; set bright ASCII code
	rst 16			; print value
	ld a, ixl		; (@MstrBlinky) IXL always comes the same
	inc ixl			; change IXL parity
	and %00000001		; keep Ab0, alternatively 0/1
	rst 16			; print value
	
	; print piece (3B)
pripie	ld e, (hl)		; load piece
	ld a, (de)		; load character
	rst 16			; print piece

; generate list of legal moves ------------------------------------------------
genlis	; read piece from board and then read vector (5B)
				; SP= $FF40 here, empty stack
	ld a, (hl)		; source piece, to be used as pointer
	or %10000010		; 1) Ab7=1: set b7=1 base     (%10000000)
				; 2) Ab1=1: makes piece black (%00000010)
	ld l, a			; pointer to pointer list
	ld d, (hl)		; VECTOR POINTER	

vecloo		; load delta and prepare loop (9B)		
		ld l, d			; point at delta
		ld a, (hl)		; read delta
		ld e, a			; DELTA
		or a			; delta=0?
		jr z, vecexi		; loop until read delta=0
		ld ixh, $02		; loop for fwd and bwd vector direction

		; pawns move in one direction only, only bwd direction (10B)
		ld l, b			; source square
		ld a, (hl)		; source piece
		cp wp			; white pawn?
		jr z, vecrev		; skip 1st vector loop iteration		
		cp bp			; black pawn?
		jr z, vecrex		; skip 1st iteration and vector reverse

subloo			; sub-vector loop preparation (1B)
			ld c, b		; TARGET SQUARE: start square

				; prepare OOB - x88 check (7B)			
tarloo				ld a, c		; current target square loaded
				add a, e	; TARGET SQ. = target + delta
				ld c, a		; new TARGET SQ
				and $88		; 0x88, famous OOB trick
				jr nz, vecrev	; NZ, OOB -> next vector
						; Z , in board -> keep going

colspl				; source color split (5B)
						; source square, already set
				bit 1, (hl)	; source piece color?
						; opt: not needed with features

				jr nz, blapie	; NZ, black -> black actions
						; Z , white -> white actions
						
whipie				; SOURCE: WHITE PIECE---------------------------
				; opt: straight pawn does not attack (6B)
						; source square, already set
				ld a, (hl)	; + source piece
				add a, e	; + delta
				cp wp - $10	; white pawn + straight move ?
				jr z, whiexi	; Z, straight not attack --> skip
				
whiata				; mark attacked (5B)
						; opt: only needed with features
				ld l, c		; target square
				inc h		; H(L)= attack board page
				ld (hl), h	; mark attacked (%10000000,b7=1)
				dec h		; H(L)= game board page
whiexi				jr posadd	; skip black pieces actions

blapie				; SOURCE: BLACK PIECES -------------------------
blatar				; target color evaluation (4B)
				ld l, c		; target square
				bit 1, (hl)	; target piece: color?
				jr nz, vecrev	; NZ, black -> next vector
						; Z,  white/empty -> continue
												
blapaw				; pawn/no pawn decision (6B)
				ld l, b		; source square
				bit 2, (hl)	; source piece: pawn?
				ld l, c		; target square, both branches
				jr z, blaadd	; Z,  no pawn -> legal move
						; NZ, pawn -> continue

blaspe				; special pawn moves (5B)
				ld a, (hl)	; + target piece
				add a, e	; + delta
				rra		; Ab0: piece + direction test 
				jr c, vecrev	; NZ, illegal -> next vector
						; Z,  legal -> continue

blaadd				; add move to legal list (1B)
						; B: source C: target, set
				push bc		; place move in stack

posadd				; COMMON AREA ---------------------------------
				; post addition behaviour (4B) 
						; L: target square, already set
				bit 0, (hl)	; target piece: occupied?
				ld l, b		; source square, both branches
				jr nz, vecrev	; NZ, piece -> next vector
						; Z,  no piece -> continue
posrad
				; opt: pawn in rank 6 (8B)
				ld a, c		; target square (0.963)
				and %01110000	; + source square rank
				add a, (hl)	; + source piece
				cp bp + $20	; black pawn in rank 6?
				jr z, tarloo	; Z , match, go 2nd hop
						; NZ, no match, continue
				; radius check (4B)		
				bit 3, (hl)	; source piece: radius check
				jr nz, tarloo	; NZ, R>1, next target
						; Z,  R=1, next vector
		
vecrev			; reverse vector (3B) ---------------------------------
			xor a			; A=0 (from WikiTI)
			sub e			; A= -E
			ld e, a			; E= -E
vecrex
subexi			; sub-vector loop end (4B)			     
			dec ixh			; sub-vector loop 
			jr nz, subloo		; (2..1)

		; vector loop end (3B)
		inc d			; vector loop
		jr vecloo		; 
vecexi	; square loop end
prinex	; next square, end of rank/board detection (9B)
	inc b			; next square
				; (@johan_koelman)
	jp m, squend		; S flag = (L=128) -> exit loop
				; (@MstrBlinky)
 	ld a, b			; A= current square
	and $08			; end of rank -> A=8, else -> A=0
	jr z, priski		; skip if not end of the rank		
	
	; end of rank actions (5B)
	add a, b		; add 8 to current square, next rank
	ld b, a			; B= new source square
	ld a, $0D		; A= <CR> at every end of rank
	rst 16			; print char
	
	; opt: colored squares, end of rank (long version only)
	inc ixl			; change C parity
	; end of square loop (2B)
priski	jp squloo		; loop through all squares
squend

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; 				BLACK MOVES
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; black pieces logic ----------------------------------------------------------
	; preparation (1B)
				; BC=&81EF, DE=&F000, HL=&7FF0 here
	ld e, h			; E=&7F, initialize best, not 100% accurate
evaloo	; recover move and exit condition (5B)
	pop bc			; B: source, C: target
	bit 3, c		; stack bottom = $2B2D?
	jr nz, evaexi		; if stack bottom -> exit

evasta	; collect initial values (7B)	
	ld h, boasth		; H(L)= game board page.
	ld a, h			; valuation= $7F, avoids negative values
	ld l, c			; target square
	add a, (hl)		; valuation= ++target piece
	ld l, b			; source square, B free now
	ld b, (hl)		; B: source PIECE value

evaato	; source attacked square (6B)
				; L: source square, already set
	inc h			; H(L)= attack board page
	bit 7, (hl)		; source square attacked?
	jr z, evaatt		; not attacked -> skip adding source piece
	add a, b		; valuation= ++ source piece

evaatt	; target attacked square (6B)
	ld l, c			; target square
	bit 7, (hl)		; target square attacked?
	jr z, evaski		; if target not attacked, skip
	sub b			; valuation= -- source piece

	; save piece valuation (1B)
evaski	ld b, a			; B: piece valuation
	
evacol	; target square valuation (11B) ----------------------------------------
	ld a, c			; A= 0rrr0ccc
				; opening heat map
	add a, $03		; A= 0000CCCC, shift priority center
	and $05			; A= 00000C0C, keep some low bits
	
evarnk				; HL= 10000000 0rrr0ccc
	add hl, hl		; shifts left towards H
	add hl, hl		; 
	add hl, hl		; HL= 000000rr r0ccc000, partly keep rank in H
	add hl, hl		; HL= 00000rrr 0ccc0000, opt: better valuation
	
	add a, h		; valuation= col weight + rank weight
	add a, b		; valuation= col weight + rank weight + pieces
	
	; maximum value check and store (8B) ----------------------------------
evamax	cp e			; compare with current maximum
	jr c, evaend		; if current eval (A) <= max eval (E), skip
	ld e, a			; update best evaluation value
	dec sp			; go back in stack
	dec sp			;
	pop ix			; recover last move in stack as current best
	
	; end of move loop (2B)
evaend	jr evaloo		; loop through all moves in stack

	; collect best move (4B)
evaexi				; BC=&2B2C, D=&F0 here
	push bc			; bottom value ($2B2D) back to stack
	push ix			; push best move to stack
	pop bc			; BC stores best move for later use

; switch sides on every loop (7B) ---------------------------------------------
whomov 	ld e, 0			; DE=&F000, needed in wailoo
				; glitch discovered by Maksim Korzh
	ld a, (de)		; read turn
	xor d			; (@johan_koelman) switch turn 
	ld (de), a		; save turn
	jr z, aftmov		; if 0, jump to black moves

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; 				WHITE MOVES 
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; read chars from keyboard and stores them ------------------------------------
whimov	; 4 loops for coords input (2B)				
				; DE=&F000 here
	ld b, $04		; loop, key read
realoo	; read from keyboard (8B)
	ld hl, laskey		; LASTKEY system variable ++
	xor a			; A=0
	ld (hl), a		; reset LASTKEY, two birds with 1 stone
	
wailoo	add a, (hl)		; load latest value of LASTKEY.
	jr z, wailoo        	; loop until a key is pressed.

	; save pressed key ($xx01-$xx05) and print it (5B)
	inc de			; (@MstrBlinky) next char
	ld (de), a		; save char in string
	rst 16			; print it
	djnz realoo		; (1..5)

; translate coords to square (13B) --------------------------------------------
tramov	ex de, hl		; (@MstrBlinky) HL: end of input string, page
traloo	ld a, (hl)		; square value
	rrd			; (HL)--nibble swap--> A:nibble swapped square
	ld a, $83 - 'a'		; rank= 8-(rankchar-48)= 56-(HL)/ $83: rev. $38
				; -'a' used to pre-adjust column character
	sub (hl)		; rank (0-7) in high nibble
	dec hl			; (@MstrBlinky) run backwards through string
	add a, (hl)		; + column-char

	ld c, b			; slide results through B and C
	ld b, a			; at end of 2nd loop everything is in place

	dec l			; (@MstrBlinky) beginning of input string?
	jr nz, traloo		; (5..1)
				; HL = $F000

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; 				AFTER MOVE
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; move piece ------------------------------------------------------------------
				; inputs: B: source square, C: target square
aftmov	; write source square and read piece in it (7B)
	ld h, boasth		; point at board page
	ld l, b			; source square

	; opt: special white pieces moves
	ld e, $00		; E=0, multiple 0s used.
	ld d, (hl)		; D: get source piece
	;ld (hl), e		; clear source square

casroo	; opt: castling (23B)
	ld a, d			; ++ source piece
	add a, b		; ++ source square
	sub c			; -- target square
caslon	cp wk+$74-$72		; white king E1->C1
	jr nz, cassho		; Z, match --> left castling
	dec l			; target square, rook (D1)
	ld (hl), wr		; target piece, rook
	ld l, $70		; source square, rook (A1)

cassho	cp wk+$74-$76		; white king E1->G1
	jr nz, casroe		; Z, match --> right castling
	inc l			; target square, rook (F1)
	ld (hl), wr		; target piece, rook
	ld l, $77		; source square, rook (H1)
	
casroe	ld (hl), e		; source square, clear rook (@MstrBlinky)

propaw	; opt: white promotion (no under-promotion) (10B)
	ld a, b			;   0rrr0ccc, source square
	and %01110000		; + 0rrr0000, keep source rank
	add a, d		; + source piece	
	cp wp + $10		; (white pawn + rank 1) check
	jr nz, proexw		; NZ, no match --> skip
			
	ld d, wq		; target piece = white queen
proexw
propab	; opt: black promotion (no under-promotion) (6B)
				; A= source rank + source piece
	cp bp + $60		; (black pawn + rank 7) check
	jr nz, proexb		; NZ, no match --> skip

	ld d, bq		; target piece = black queen
proexb
paspaw	; opt: en-passant pawn (14B)
	cp wp + $30		; (pawn + rank 5) check
	jr nz, pasexi		; NZ, no match --> exit
	ld a, b			; + source square
	sub c			; - target square
	rra			; diagonal move is odd number 
	jr nc, pasexi		; NC, even --> exit
				; C , odd --> continue		
	ld a, c			; target square
	add a, $10		; target square', 1 row below
	ld l, a			; target square'
	ld (hl), e		; clear target square'
pasexi

aftdes	; write target square with source piece (1B)
	ld l, c			; (H)L: target square

chkmat 	; checkmate with exit (3B), board is not updated in screen
	bit 6, (hl)		; captured piece is the king, pih 
	ret nz			; (@johan_koelman) return prompt at check mate

	; write target (1B)
aftnok	ld (hl), d		; write target square

	; back to the beginning (3B)
	jp befmov		; jump to before move code

; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
; piece values
; Bit	Meaning		Field meaning
; b0 	O, Occupied 	1: non-empty square	0: empty square
; b1	C, Color 	1: black 		0: white		
; b2	P, Pawn 	1: pawn 		0: other piece		Piece value b0
; b3	R, Radius 	1: >1 hop(B,R,Q) 	0: 1 hop(P,N,K)		Piece value b1
; b4	V, Value b2							Piece value b2
; b5	V, Value b3							Piece value b3
; b6	K, King		1: king			0: other piece 		piece value b4
; b7	0		not used. reason is to avoid overflow during valuation
; 				; 0 KVVRP CO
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
; -----------------------------------------------------------------------------
; DATA ------------------------------------------------------------------------
; -----------------------------------------------------------------------------

; Memory page -----------------------------------------------------------------
org (boasth-1)*256		;
	defb ' '		;
org (boasth-1)*256 + bp
	defm 'p'		; change this chars to get any language
org (boasth-1)*256 + bn
	defb 'n'		;
org (boasth-1)*256 + bb
	defb 'b'		;
org (boasth-1)*256 + br
	defb 'r'		;
org (boasth-1)*256 + bq
	defb 'q'		;
org (boasth-1)*256 + bk
	defb 'k'		;

org (boasth-1)*256 + wp
	defm 'P'		;
org (boasth-1)*256 + wn
	defb 'N'		;
org (boasth-1)*256 + wb
	defb 'B'		;
org (boasth-1)*256 + wr
	defb 'R'		;
org (boasth-1)*256 + wq
	defb 'Q'		;
org (boasth-1)*256 + wk
	defb 'K'		;

; Memory page -----------------------------------------------------------------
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
;org boasth*256+$10
;		defb bp, bp, bp, bp, bp, bp, bp, bp
;org boasth*256+$60
;		defb wp, wp, wp, wp, wp, wp, wp, wp
org boasth*256+$70
		defb wr, wn, wb, wq, wk, wb, wn, wr
endif

				; pointers to vectors
org boasth*256+$80+02
		defb	$F0	; empty space
org boasth*256+$80+bp	
		defb	$FA	; pawn
org boasth*256+$80+bn
		defb	$F4	; knight
org boasth*256+$80+bb
		defb	$FB	; bishop
org boasth*256+$80+br
		defb	$F1	; rook
org boasth*256+$80+bq
		defb	$F9	; queen
org boasth*256+$80+bk
		defb	$F9	; king

veclis				; vectors describing piece moves
org boasth*256+$F1	
		defb	$01, $10		; R
org boasth*256+$F4	
		defb	$E1, $F2, $12, $21	; N
org boasth*256+$F9	
		defb	$01, $10, $0F, $11 	; Q/K(+0), P(+1), B(+2)

; Memory page -----------------------------------------------------------------
org (boasth+1)*256		; current attacked squares board