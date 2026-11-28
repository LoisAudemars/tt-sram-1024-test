## How it works

The 8-bit accumulator CPU shares a single-port 1024 × 8-bit SRAM between code and data. The 10-bit program counter starts at `0x000`. The CPU supports the following instructions.

| Opcode | Instruction | Operand |
| --- | --- | --- |
| `10` | Load the accumulator | Immediate byte |
| `11` | Add to the accumulator | Immediate byte |
| `12` | Store the accumulator | Address |
| `13` | Load the accumulator from SRAM | Address |
| `14` | Subtract from the accumulator | Immediate byte |
| `15` | Jump | Address |
| `16` | Jump if the zero flag is set | Address |
| `FF` | Halt | |

An address operand uses two bytes. The first byte holds bits 7 through 0 and the bottom two bits of the second byte hold bits 9 and 8. Subtraction sets carry when there is no borrow.

## How to test

Reset the design by pulsing the clock with `rst_n` low, then release reset. The host can now read and write SRAM. All `uio` pins are inputs.

### Load over UART

1. Drive the project clock at **50 MHz**. Connect the UART adapter's TX to `uio[7]` and connect the grounds.
2. With the UART line idle high, set `ui_in = 0xC1` and hold it throughout the transfer. Send raw bytes at **115200 baud, 8N1**. For example, send the five bytes `10 05 11 03 FF`. Each loading session starts at SRAM address `0x000` and accepts up to 1,024 bytes.
3. Wait for the last stop bit to finish, then set `ui_in = 0xC0` for at least one clock cycle to start execution. Set `ui_in = 0x01` to check for halt on `uo_out[0]`, then set `ui_in = 0x00` to read the accumulator. The example leaves `0x08`.

### Load through the parallel pins

1. To select an SRAM bank, set `ui_in` to `0x40`, drive address bits 9 through 6 on `uio_in[3:0]`, and pulse the clock.
2. To write a byte, set `ui_in` to `0x80` OR the low six address bits, drive the byte on `uio_in`, and pulse the clock. To read a byte, drive only the low six address bits on `ui_in`, pulse the clock, and sample `uo_out`.
3. Load `10 05 11 03 FF` at addresses `0x000` through `0x004`. Pulse the clock with `ui_in = 0xC0` to give the CPU control of the SRAM. Keep clocking with `ui_in = 0x01` until `uo_out[0]` is high. In this status view, `uo_out[1]` reports zero and `uo_out[2]` reports carry.
4. Set `ui_in = 0x00` to read the accumulator on `uo_out`. The example program leaves `0x08`. Pulse the clock with `rst_n` low to return control of the SRAM to the host. SRAM contents persist across reset.

## External hardware

A Tiny Tapeout demo board or another host can drive the input pins and clock. Serial loading also requires a UART transmitter with a signal level compatible with the board.
