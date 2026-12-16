# ChesSkelet

A size-oriented chess program for the ZX Spectrum (Z80), by Alex Garcia and contributors. See the preserved source headers for original credits. The objective is minimum program size, with execution speed secondary. This is a private recovery snapshot, not a public release.

## Editions

| Edition | Source | Status |
| --- | --- | --- |
| Tiny | `tiny/chesskelet-233.asm` | Selected current source; 233 B stated in source |
| Full | `full/chesskelet-323.asm` | Recovered L2-323 / l2.031 source and TAP; 323 B reported |
| Two-ply | `two-ply/chesskelet-257.asm` | Reference scoring, 257 B stated in source |
| Two-ply | `two-ply/chesskelet-256.asm` | Optimized candidate, 256 B stated in source |

Historical Tiny and Full sources v1.008 and v1.103 are preserved in `tiny/archive/` and `full/archive/`, respectively. All eight selected assembly sources are now present. Historical executable images have not been recovered; see [CHANGELOG](CHANGELOG.md) and [Testing](docs/TESTING.md).

## Documentation

- [Architecture](docs/ARCHITECTURE.md)
- [Optimization](docs/OPTIMIZATION.md)
- [Testing](docs/TESTING.md)
- [Changelog](CHANGELOG.md)

The assembly sources are preserved byte-for-byte, including original formatting and annotations. Sizes refer to occupied program code and initialized data, not a contiguous RAM image or snapshot file. Original TAPs are included for all four selected current sources; Tiny and Two-ply also have original BIN and symbol files. Fresh assembly and execution verification are pending; no executable has been fabricated. The source comments identify ZXSpin, SpectNetIde (historical, not all versions) and SjASM as toolchains. See testing notes for entry-point caveats.

No new license is assigned by this recovery; original authorship and notices are retained.
