# ChesSkelet — Where we are

Updated: 2026-12-17. This is the entry point when resuming development.
Update it at meaningful milestones; keep detailed history and experiments in the linked documents.

## Current baseline

Source preservation is complete for the eight selected versions. This is a
recovery snapshot, not a new official release.

| Edition | Historical v1.008 | Historical v1.103 | Selected current source |
| --- | ---: | ---: | --- |
| Tiny | 270 B | 266 B | [233 B](tiny/chesskelet-233.asm) |
| Full | 353 B | 348 B | [323 B](full/chesskelet-323.asm) |
| Two-ply | — | — | [257 B reference](two-ply/chesskelet-257.asm), [256 B optimized](two-ply/chesskelet-256.asm) |

The eight ASM files were checked against the recovered originals. Sizes refer
to occupied code and initialized data; historical sizes have not been newly
assembled. The 256-byte candidate raises all root scores by one relative to
257, preserving order within the documented score bounds. Historical tests
reported the same selected moves in 1,500 positions. No new emulator run was
performed during repository recovery.

## Decisions to retain

- Primary objective: minimum occupied bytes; execution speed is secondary.
- Keep the 0x88 board and compact piece encoding; human plays white, engine black.
  Do not mistake the compact move generator for complete FIDE legality.
- Tiny and Full are single-ply; Two-ply applies a black candidate, considers
  white replies and restores the board before ranking it.
- Retain the selected versions and official historical cuts only. Future
  intermediate optimizations belong in Git history, not separate editions.
- Preserve the original ASM formatting and integrated change annotations.
  No new license has been assigned.

## Resume here

Read [Architecture](docs/ARCHITECTURE.md), [Optimization](docs/OPTIMIZATION.md),
[Testing](docs/TESTING.md) and [Changelog](CHANGELOG.md). Start from the selected
edition relevant to the next task. For two-ply optimization use 257 as the
reference score model and 256 as the smaller candidate.

Before changing the generator or scoring, restore the original fixtures from
the local recovery archive Chesskelet-recovery-v3.zip using the procedure in
Testing. The complete position datasets and emulator/build fixtures are not
committed; archived test results are historical evidence. Verify recovered
test tooling against the original archive before relying on it. Recheck
entry point, stack/ROM contracts, candidate generation, board restoration
and selected moves for any optimization.

No compulsory new feature is scheduled. Source preservation has been accepted;
fresh builds and TAP files were not required for this milestone. The repository
visibility was still public at the audit; the intended private setting remains
an owner-side action if desired.
