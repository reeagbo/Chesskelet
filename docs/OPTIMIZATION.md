# Optimization

The primary metric is occupied code plus initialized data bytes. Speed is secondary. Keep the original ASM formatting and `'*` annotations in integrated sources. Intermediate experiments are not additional product editions.

## Historical reduction

The v1.103 editions replace the two explicitly initialized pawn ranks (16 bytes) with a shared 12-byte startup routine, as annotated in both sources. These sources preserve the original implementation without backporting subsequent improvements.

## Generator and shared code

- Share A=0 between the post-candidate path and vector reversal (`SUB E` negates E when A=0). Move the reload of C into the ray loop; restore the source pointer before reversing. This saves an instruction and addresses the original friendly-blocker pointer defect.
- Normalize the alternate AF flag contract between vector directions. Historical tests identified an omitted black pawn diagonal; the corrected generator recovers this move. ROM display side effects on alternate AF must not be assumed away.
- Exploit 0x88 validity, page-based addressing, piece-indexed lookup tables, implicit zero-filled gaps and reused vector lists. A historical constrained layout search found 15 nonzero pointer/vector bytes across 738,417 compatible layouts; it is not a global lower bound.
- Use compact RLD conversion of ASCII coordinate pairs. Preserve the input domain and ROM contracts when comparing alternatives.
- Use the destination-file preference `((C >> 1 with rotate) XOR C) AND 3`, giving 0,1,3,2,2,3,1,0 across files. The preference is deliberately smaller than a pawn code.

## Two-ply

- Shared make/unmake and scoring code; distinguish leaf versus root through the moved piece's color bit.
- Reuse H=$7F to address state via `LD L,H`; push HL as a list boundary, keeping the parent coordinates unmodified. This yielded 257 bytes while preserving reference scores.
- In 256, replace `SCF; SBC A,E` by `SUB E`. The recovered sources differ in this executable sequence, plus comments. Root evaluation increases by one, while leaf evaluation stays the same. The recovered original report bounds root scores at 59–194 (base 126) and 60–195 (base 127), from capture values 0–65, reply values 0–67 and preference 0–3. Within this model the offset cannot wrap or cross the zero initial best-score threshold; ordering and ties are preserved. Historical regression results are in TESTING.md.
- KEY_INPUT ($10A8) replaces direct LAST_K polling in the recovered two-ply editions. This saves code but consumes a pending key differently from the older polling path. Keep that interface distinction explicit.

## Retention policy

Keep official historical releases, the selected Tiny and Full versions, and the 257/256 two-ply pair. Do not duplicate every one-byte intermediate in the repository. Record consequential behavioral differences and rejected approaches here instead; use Git history for future changes.
