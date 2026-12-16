# Testing

## Recovery status

The eight selected ASM sources are recovered. Historical executable images were not supplied. No fresh assembly or emulator run is required for this source-preservation milestone. The recovery ZIP contains original TAPs for the four current sources and BIN/SYM files for Tiny and Two-ply, plus the original two-ply harness, datasets, boot images and JSON reports. Historical results below are evidence from the prior development sessions, not newly executed tests.

| Source | Original filename | Expected occupied size |
| --- | --- | ---: |
| Tiny | ChesSkelet-corta-233B-integrada.asm | 189 code + 44 data = 233 B |
| Two-ply reference | ChesSkelet-ENSAYO-2niveles-257B-frontera-HL.asm | 213 + 44 = 257 B |
| Two-ply optimized | ChesSkelet-ENSAYO-2niveles-256B-frontera-HL-base127.asm | 212 + 44 = 256 B |
| Full | ChesSkelet-L2-323.asm | 323 B reported by original archive |

## Reproduction checklist

1. Assemble the unchanged sources with the original ZXSpin/SjASM-compatible toolchain. Preserve sparse ORG layout; count emitted code and initialized data, excluding gaps and runtime-generated pawns. Produce map and snapshot files. Confirm initial values and actual entry point before running. The Tiny/two-ply source headers specify `RANDOMIZE USR 32775`; their ORG declarations are not the same address. The recovered Full source specifies the same BASIC entry address. Use the original TAP loader and check entry state rather than guessing from the first ORG directive.
2. Compare candidate lists against an independent 0x88 move model, including blockers, both pawn capture directions, ray termination, and edge squares.
3. Compare root and reply scores, chosen moves, tie-breaking, board restoration, stack balance, IY preservation, ROM display effects, and interrupt behavior.
4. Exercise every valid origin/destination coordinate pair, keyboard with pending characters, real king captures, and positions without candidates. Verify the 256-byte offset cannot cause wraparound, a changed score-floor outcome, or different zero-score termination.
5. The original two-ply suite uses Python, z80, skoolkit and python-chess. With the build fixtures and datasets from the recovery archive in place, run `python tests/two-ply/test_iteration.py` from the repository root. Dependency versions were not pinned in the recovered materials.

## Historical reported evidence

The December 1, 2026 comparison of 257 and 256 reported 1,500 positions per variant, 42,933 black candidates and 1,295,410 white replies, with no change in selected moves. The 257-byte edition retained reference scores; the 256-byte edition shifted root scores by +1. These are reported historical counts, not freshly verified here.

A recovered earlier generator analysis reported the following separate 500-position experiment: the original 240-byte reference generated 15,268 black candidates; source-pointer correction yielded 15,448 (7 changed choices); source-pointer plus pawn-diagonal correction yielded 15,661 (33 changed choices). This is evidence for the earlier corrections, not proof of equivalence of the final Tiny. That earlier study also reported 4,096 valid coordinate pairs, generator checks against an independent model, and ROM keyboard tests.

The earlier analysis found that KEY_INPUT preserves a pending key where the manual LAST_K polling path discards it. Include this deliberate behavioral distinction in regression testing. The comparison suite does not establish full chess legality.

## Recovery-time integrity checks

All four recovered TAP containers passed their block XOR checksum checks. Tiny and both Two-ply TAPs contain the corresponding recovered BIN payload. The Full ASM/TAP pair was extracted from `ChesSkelet-L2-323.zip`. The uploaded Full source's Git blob SHA matches the extracted original exactly. These checks do not constitute a fresh build.

The original Tiny verification report records Pasmo reassembly and a 189 + 44 byte occupied-size count. The Two-ply original result files report 213 + 44 and 212 + 44 bytes for 257 and 256 respectively.

## Historical source provenance and entry points

The following SHA-256 values identify the original files as received. Sizes are historical reported occupied sizes, not independently reassembled here. The v1.103 header entry address and first ORG differ; retain both verbatim and verify the original loader/ROM entry convention before execution.

| Archived source | Reported bytes | Header USR | First ORG | SHA-256 |
| --- | ---: | ---: | ---: | --- |
| `tiny/archive/chesskelet-s1.008.asm` | 270 | 30000 | 30000 | `f9f54ae06f562120b2a36f836947dc6cc670f105321eb4729493aad3b866f5db` |
| `tiny/archive/chesskelet-s1.103.asm` | 266 | 39943 | 40000 | `4462268e8c6c819224f8b201966b28fdbfdc921a0fb41e9de3001afbf07b2ebb` |
| `full/archive/chesskelet-l1.008.asm` | 353 | 30000 | 30000 | `879ab680ba7c8ebba6713e0285179c18e9b0859dea85c145bf928b63ea5338b3` |
| `full/archive/chesskelet-l1.103.asm` | 348 | 39943 | 40000 | `e86eadac9f0e12f2698c4761967f5a93e0386b3bd0844075eb6c6158a18baa7a` |

## Restoring the original fixtures

The original binary fixtures, full position datasets and optional release images are retained in `Chesskelet-recovery-v3.zip`. To restore them from that local archive without assembling anything, run `python tests/restore_fixtures.py /path/to/Chesskelet-recovery-v3.zip` from the repository root. Add `--all` for the optional release images. The restoration helper validates SHA-256 against the committed manifest and refuses to overwrite a modified file. The full emulator regression requires these fixtures; the scripts and original result reports are committed separately.
