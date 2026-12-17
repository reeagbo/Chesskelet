# ChesSkelet

A size-oriented chess program for the ZX Spectrum (Z80), by Alex Garcia and contributors. See the preserved source headers for original credits. The objective is minimum program size, with execution speed secondary. This repository is a recovery snapshot, not a new official release.

## Resuming development

Read [WHERE_WE_ARE.md](WHERE_WE_ARE.md) first for the current baseline, decisions and next steps.

## Editions

| Edition | Source | Status |
| --- | --- | --- |
| Tiny | [233 B](tiny/chesskelet-233.asm) | Selected current source |
| Full | [323 B](full/chesskelet-323.asm) | Recovered L2-323 / l2.031 |
| Two-ply | [257 B](two-ply/chesskelet-257.asm) | Reference scoring |
| Two-ply | [256 B](two-ply/chesskelet-256.asm) | Optimized candidate |

Historical Tiny and Full sources v1.008 and v1.103 are preserved in [tiny/archive](tiny/archive/) and [full/archive](full/archive/), respectively. All eight selected assembly sources are present.

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Optimization](docs/OPTIMIZATION.md)
- [Testing](docs/TESTING.md)
- [Changelog](CHANGELOG.md)

Sizes refer to occupied program code and initialized data, not a contiguous RAM image or snapshot file. This recovery preserves the original assembly formatting and annotations. The source comments identify ZXSpin, SpectNetIde (historical, not all versions) and SjASM as toolchains. See testing notes for entry-point caveats. Executable files and fresh assembly are not required for this source-preservation milestone.

No new license is assigned by this recovery; original authorship and notices are retained.
