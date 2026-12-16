# Architecture

## Board and pieces

The engine uses a 0x88 board in page $7F. Each valid square has a rank in the high nibble and a file in the low nibble; a nonzero result from masking with $88 identifies an invalid square. In the selected current Tiny and two-ply sources, the scan starts from $7FFF and increments L without propagating a carry into H. In the selected current sources and v1.103, initial back ranks are stored as data; pawns are created at startup. The v1.008 sources store the initial pawn ranks as data as well.

Each occupied square is a byte: bit 0 occupancy, bit 1 color (black = 1), bit 2 pawn, bit 3 sliding radius, bits 4–5 value contribution, bit 6 king. Bit 7 is clear. White codes are $05, $11, $19, $29, $39, $41 for P/N/B/R/Q/K; black codes add 2. Values intentionally serve as both piece identifiers and evaluation weights.

The upper part of page $7F contains piece-indexed vector pointers and signed vector lists. The current editions use a character lookup table indexed by piece code; in the four historical sources it is in page $7E (`boasth - 1`), whereas the current Tiny and two-ply sources use page $82. Tiny and Full use page $80 as an attack map; the two-ply implementation does not need it. In two-ply, $7F7F holds search/phase state and also provides a stack delimiter. Keyboard coordinates use $F001–$F004.

## Move generation and interface

The generator walks the piece vector lists, traversing sliding rays until blocked. Pawn direction and occupancy rules are encoded compactly. Candidate coordinates are held in B (origin), C (destination), and stacked as a word. IX holds the selected move. The engine is designed around the Spectrum ROM for display and keyboard interaction, not a portable standalone API. The user plays white; the engine plays black. King capture terminates the real move path. These routines are not a claim of full FIDE legality, checkmate detection, or input validation.

## Tiny (233 B)

The single-ply evaluation starts with 92 plus a destination-file preference (0,1,3,2,2,3,1,0). It adds the captured piece code and conditionally rewards leaving an attacked source or penalizes entering an attacked destination, using the white attack map. The largest score wins; the inherited comparison updates on ties. The source identifies 189 bytes of code and 44 bytes of data.

## Full (323 B)

The recovered long-edition source uses an attack map, square brightness, rank/file preferences, black pawn double-step logic, promotion and compact special-move handling. Do not infer full chess legality from these routines. The selected L2-323 source combines the s2.030/cs240 base with the l1.103 feature blocks. It uses RLD coordinate conversion, compact castling and en passant handling, and automatic queen promotion.

## Two-ply (257 / 256 B)

Each black candidate is applied, white replies are generated, and the maximum white capture value is selected. Each reply and then the original black candidate is undone before comparing its score. The root score is base + captured white piece code − maximum white reply capture code + black destination-file preference. The base is 126 in the 257-byte edition and 127 in the 256-byte edition. This is a two-ply minimax-like material heuristic, not a general-purpose chess evaluator.

DE saves the moved piece and victim across a candidate; BC stores coordinates; IX stores the best move. The descent saves DE, IX, BC and a $7F7F delimiter on the stack, then shares generation with the white reply phase. The delimiter is distinguished from the ROM return by the source's bit tests. Restoration order and ROM register/flag contracts are essential to correctness. The leaf evaluates the captured black piece code; the root evaluates the capture minus the strongest reply. Both share the unmake/score path.
