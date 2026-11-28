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

### GPIO registers

| Address | Register | `LDA` | `STA` |
| --- | --- | --- | --- |
| `0x0F0` | `GPIO_DATA` | Reads the synchronized levels on `uio[7:0]` | Updates the output value for all eight pins |
| `0x0F1` | `GPIO_DIR` | Reads the direction bits | Sets each pin to input (0) or output (1) |

Reset sets the direction and output value to zero, so all eight pins start as inputs. The GPIO addresses apply to CPU data accesses. Instruction fetches, UART loading and parallel SRAM access still use the full SRAM address range, including those two addresses.

## How to test

Reset the design by pulsing the clock with `rst_n` low, then release reset. The host can now read and write SRAM, with all `uio` pins configured as inputs.

Parallel readback on `uo[6:0]` exposes the seven low bits of the SRAM data or accumulator. SRAM writes and CPU operations still use full eight-bit bytes. The remaining output, `uo[7]`, carries the poem UART stream.

### Load over UART

1. Drive the project clock at **50 MHz**. Connect the UART adapter's TX to `uio[7]` and connect the grounds.
2. With the UART line idle high, set `ui_in = 0xC1` and hold it throughout the transfer. Send raw bytes at **115200 baud, 8N1**. For example, send the five bytes `10 05 11 03 FF`. Each loading session starts at SRAM address `0x000` and accepts up to 1,024 bytes.
3. Wait for the last stop bit to finish, then set `ui_in = 0xC0` for at least one clock cycle to start execution. Set `ui_in = 0x01` to check for halt on `uo_out[0]`, then set `ui_in = 0x00` to read the low seven bits of the accumulator on `uo[6:0]`. The example leaves `0x08`.

To test GPIO, send `10 01 12 F1 00 10 01 12 F0 00 FF`. After starting the CPU, `uio[0]` is driven high and the other GPIO pins remain inputs. Release external drivers on any pins the program will configure as outputs. This includes the UART adapter's TX on `uio[7]` if the program will use that pin as an output.

### Receive the poem over UART

With the project clock at **50 MHz**, connect `uo[7]` to a UART adapter's RX and connect the grounds. Select **115200 baud, 8N1** in the serial terminal. The poem starts when reset is released and keeps repeating during loading, SRAM reads and writes, and CPU execution.

### Load through the parallel pins

1. To select an SRAM bank, set `ui_in` to `0x40`, drive address bits 9 through 6 on `uio_in[3:0]`, and pulse the clock.
2. To write a byte, set `ui_in` to `0x80` OR the low six address bits, drive the byte on `uio_in`, and pulse the clock. To read the low seven data bits, drive only the low six address bits on `ui_in`, pulse the clock, and sample `uo[6:0]`.
3. Load `10 05 11 03 FF` at addresses `0x000` through `0x004`. Pulse the clock with `ui_in = 0xC0` to give the CPU control of the SRAM. Keep clocking with `ui_in = 0x01` until `uo_out[0]` is high. In this status view, `uo_out[1]` reports zero and `uo_out[2]` reports carry.
4. Set `ui_in = 0x00` to read the low seven bits of the accumulator on `uo[6:0]`. The example program leaves `0x08`. Pulse the clock with `rst_n` low to return control of the SRAM to the host. SRAM contents persist across reset.

## External hardware

A Tiny Tapeout demo board or another host can drive the input pins and clock. Serial loading also requires a UART transmitter with a signal level compatible with the board.
