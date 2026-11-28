![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg)

# Tiny Tapeout 8-bit CPU with 1 KiB SRAM

The CPU fetches instructions and reads and writes data through the IHP 1024 × 8-bit SRAM macro. A host can load programs over UART or through the parallel Tiny Tapeout pins and inspect SRAM before starting the CPU or after resetting it.

- [Instruction set and pin protocol](docs/info.md)
- [RTL and gate-level simulation](test/README.md)
