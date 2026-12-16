# Changelog

Sizes are occupied code plus initialized data, not file lengths.

| Release / variant | Tiny | Full | Two-ply |
| --- | ---: | ---: | ---: |
| v1.008 (historical) | 270 | 353 | — |
| v1.103 (historical) | 266 | 348 | — |
| Recent selected editions | 233 | 323 | — |
| Two-ply reference | — | — | 257 |
| Two-ply optimized | — | — | 256 |

## Historical releases

- v1.008: the initial pawn ranks are stored as data; the sources begin at `ORG 30000`.
- v1.103: both editions create pawns at startup, reducing the stored board data. The sources begin at `ORG 40000`; the header specifies `RANDOMIZE USR 39943`. Historical sizes are recorded values, not newly assembled measurements.

## November–December 2026

- Tiny: generator corrections, shared zeroing and vector reversal, compact column preference and input conversion; integrated 233-byte source selected.
- Full: L2-323 source recovered from the original L2-323 archive. The l2.031 archive contains the same source with an added version-header line. The older 335-byte candidate is not retained.
- Two-ply: initial implementation and intermediate reductions established the make/unmake search; these are documented but not retained as separate versions. The 257-byte source uses a stack boundary at $7F7F and preserves reference scores. The 256-byte derivative removes one instruction and raises the root score by one, subject to unsigned comparison and termination constraints.

Historical releases are stored under `tiny/archive/` and `full/archive/`. Only official historical releases and selected current implementations are retained as independent source files; subsequent development history belongs in Git.
