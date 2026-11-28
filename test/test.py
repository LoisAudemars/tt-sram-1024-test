# SPDX-FileCopyrightText: © 2024 Uri Shaked
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, Timer

BANKSEL = 1 << 6
WE = 1 << 7
START = BANKSEL | WE
UART_LOAD = START | 1


async def send_uart_byte(dut, byte, stop=1):
    for bit in [0, *((byte >> i) & 1 for i in range(8)), stop]:
        dut.uio_in.value = bit << 7
        await Timer(8681, unit="ns")  # 115200 baud, independent of clk


@cocotb.test()
async def test_sram(dut):
    dut._log.info("start")
    clock = Clock(dut.clk, 10, unit="us")
    cocotb.start_soon(clock.start())

    dut._log.info("ena")
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0

    dut._log.info("reset")
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)

    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)

    # All the bidirectional ports are used for the din signal, so they should be inputs
    assert int(dut.uio_oe.value) == 0

    dut._log.info("write 4 bytes to addresses 8, 9, 10, 11")
    dut.ui_in.value = WE | 8
    dut.uio_in.value = 0x55
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = WE | 9
    dut.uio_in.value = 0x66
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = WE | 10
    dut.uio_in.value = 0x77
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = WE | 11
    dut.uio_in.value = 0x88
    await ClockCycles(dut.clk, 1)

    dut._log.info("read back the bytes and verify they are correct")
    dut.ui_in.value = 8
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0x55

    dut.ui_in.value = 9
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0x66

    dut.ui_in.value = 10
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0x77

    dut.ui_in.value = 11
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0x88

    dut._log.info("write a byte at address 12")
    dut.ui_in.value = WE | 12 
    dut.uio_in.value = 0x99
    await ClockCycles(dut.clk, 1)

    dut._log.info("overwrite the byte at address 10")
    dut.ui_in.value = WE | 10
    dut.uio_in.value = 0xaa
    await ClockCycles(dut.clk, 1)

    dut._log.info("read back the bytes and verify they are correct")
    dut.ui_in.value = 12
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0x99

    dut.ui_in.value = 10
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xaa

    dut.ui_in.value = 8
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0x55

    dut._log.info("Switch to bank 3 and write a byte at addresses 10, 11")
    dut.ui_in.value = BANKSEL
    dut.uio_in.value = 3
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = WE | 10
    dut.uio_in.value = 0xbb
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = WE | 11
    dut.uio_in.value = 0xcc
    await ClockCycles(dut.clk, 1)

    dut._log.info("read back the bytes and verify they are correct")
    dut.ui_in.value = 10
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xbb

    dut._log.info("Switch to bank 8 and write a byte at addresses 10, 11")
    dut.ui_in.value = BANKSEL
    dut.uio_in.value = 8
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = WE | 10
    dut.uio_in.value = 0x10
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = WE | 11
    dut.uio_in.value = 0x11
    await ClockCycles(dut.clk, 1)

    dut._log.info("Switch to bank 0 and verify the byte at address 10 is still correct")
    dut.ui_in.value = BANKSEL
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 1)

    dut.ui_in.value = 10
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xaa

    dut._log.info("Bank select and read back the byte at addresses 11, 10")
    dut.ui_in.value = BANKSEL | 11
    dut.uio_in.value = 3
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xcc

    dut.ui_in.value = 10
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xbb

    dut._log.info("Chaning the bank while bank_sel is high and verify the data")

    dut.ui_in.value = BANKSEL | 10
    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xaa

    dut.uio_in.value = 3
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xbb

    dut.uio_in.value = 0
    await ClockCycles(dut.clk, 2)
    assert int(dut.uo_out.value) == 0xaa

    dut._log.info("all good!")


@cocotb.test()
async def test_all_sram_addresses(dut):
    dut.ena.value = 1
    dut.rst_n.value = 0
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    cocotb.start_soon(Clock(dut.clk, 10, unit="us").start())
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1

    # Across both passes every address has a unique pair of bytes.
    for shift in (0, 8):
        for write in (True, False):
            for bank in range(16):
                dut.ui_in.value = BANKSEL
                dut.uio_in.value = bank
                await FallingEdge(dut.clk)
                for offset in range(64):
                    address = (bank << 6) | offset
                    expected = (address >> shift) & 0xFF
                    dut.ui_in.value = offset | (WE if write else 0)
                    if write:
                        dut.uio_in.value = expected
                    await FallingEdge(dut.clk)
                    if not write:
                        assert int(dut.uo_out.value) == expected, f"SRAM address {address:#05x}"


@cocotb.test()
async def test_cpu_with_sram(dut):
    dut.ena.value = 1
    dut.rst_n.value = 0
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    cocotb.start_soon(Clock(dut.clk, 10, unit="us").start())
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1

    async def select_bank(address):
        dut.ui_in.value = BANKSEL
        dut.uio_in.value = address >> 6
        await FallingEdge(dut.clk)

    async def write_byte(address, data):
        await select_bank(address)
        dut.ui_in.value = WE | (address & 0x3F)
        dut.uio_in.value = data
        await FallingEdge(dut.clk)

    async def read_byte(address):
        await select_bank(address)
        dut.ui_in.value = address & 0x3F
        await FallingEdge(dut.clk)
        return int(dut.uo_out.value)

    program = {
        0x000: [
            0x10, 0x05,        # LDI 5
            0x11, 0x03,        # ADDI 3
            0x12, 0xFF, 0x03,  # STA 0x3FF
            0x10, 0x00,        # LDI 0
            0x13, 0xFF, 0x03,  # LDA 0x3FF
            0x14, 0x08,        # SUBI 8
            0x16, 0xFF, 0x01,  # JZ 0x1FF
            0xFF,              # HLT if the branch is missed
        ],
        0x1FF: [
            0x10, 0xA5,        # LDI 0xA5, with the immediate at 0x200
            0x12, 0xFE, 0x03,  # STA 0x3FE
            0x15, 0x00, 0x03,  # JMP 0x300
        ],
        0x300: [0xFF],         # HLT
    }
    for base, code in program.items():
        for offset, byte in enumerate(code):
            await write_byte(base + offset, byte)
    await write_byte(0x1FE, 0x55)
    assert await read_byte(0x000) == 0x10
    assert await read_byte(0x200) == 0xA5

    dut.ui_in.value = START
    await FallingEdge(dut.clk)
    dut.ui_in.value = 1
    for _ in range(120):
        await FallingEdge(dut.clk)
        if int(dut.uo_out.value) & 1:
            break
    else:
        assert False, "CPU did not halt"

    assert int(dut.uo_out.value) == 0x01
    # While halted, this host write must have no effect on the SRAM.
    dut.ui_in.value = WE
    dut.uio_in.value = 0x99
    await FallingEdge(dut.clk)
    assert int(dut.uo_out.value) == 0xA5
    assert int(dut.uio_oe.value) == 0

    dut.rst_n.value = 0
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    assert await read_byte(0x000) == 0x10
    assert await read_byte(0x1FE) == 0x55
    assert await read_byte(0x1FF) == 0x10
    assert await read_byte(0x3FE) == 0xA5
    assert await read_byte(0x3FF) == 0x08


@cocotb.test()
async def test_uart_program_load(dut):
    dut.ena.value = 1
    dut.rst_n.value = 0
    dut.ui_in.value = 0
    dut.uio_in.value = 0x80
    cocotb.start_soon(Clock(dut.clk, 20, unit="ns").start())
    await ClockCycles(dut.clk, 4)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1

    program = [0x10, 0x05, 0x11, 0x03, 0x12, 0xFF, 0x03, 0xFF]
    # SRAM persists across tests. Give every target byte a distinct old value.
    dut.uio_in.value = 0xA5
    for address in range(len(program)):
        dut.ui_in.value = WE | address
        await FallingEdge(dut.clk)

    dut.ui_in.value = UART_LOAD
    await ClockCycles(dut.clk, 4, rising=False)

    # A frame with an invalid stop bit must leave the write pointer at zero.
    await send_uart_byte(dut, 0xFF, stop=0)
    dut.uio_in.value = 0x80
    await Timer(8681, unit="ns")

    for byte in program:
        await send_uart_byte(dut, byte)
    await FallingEdge(dut.clk)

    # Check the image through the parallel interface before starting the CPU.
    for address, byte in enumerate(program):
        dut.ui_in.value = address
        await FallingEdge(dut.clk)
        actual = int(dut.uo_out.value)
        assert actual == byte, f"UART load at {address:#05x}: expected {byte:#04x}, got {actual:#04x}"

    dut.ui_in.value = START
    await FallingEdge(dut.clk)
    dut.ui_in.value = 1
    for _ in range(60):
        await FallingEdge(dut.clk)
        if int(dut.uo_out.value) & 1:
            break
    else:
        assert False, "CPU did not halt after UART load"

    dut.ui_in.value = 0
    await FallingEdge(dut.clk)
    assert int(dut.uo_out.value) == 0x08

    dut.rst_n.value = 0
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    dut.ui_in.value = BANKSEL
    dut.uio_in.value = 0xF
    await FallingEdge(dut.clk)
    dut.ui_in.value = 0x3F
    await FallingEdge(dut.clk)
    assert int(dut.uo_out.value) == 0x08  # STA 0x3FF


@cocotb.test()
async def test_uart_gpio_program(dut):
    dut.ena.value = 1
    dut.rst_n.value = 0
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    cocotb.start_soon(Clock(dut.clk, 20, unit="ns").start())
    await FallingEdge(dut.clk)
    assert int(dut.uio_oe.value) == 0
    dut.rst_n.value = 1

    # Seed instructions in SRAM under the GPIO addresses.
    dut.ui_in.value = BANKSEL
    dut.uio_in.value = 0x03
    await FallingEdge(dut.clk)
    for offset, byte in enumerate((0x10, 0x5A, 0xFF), start=0x30):
        dut.ui_in.value = WE | offset
        dut.uio_in.value = byte
        await FallingEdge(dut.clk)

    dut.ui_in.value = UART_LOAD
    dut.uio_in.value = 0x80
    await ClockCycles(dut.clk, 4)
    await FallingEdge(dut.clk)
    program = [
        0x10, 0x05,        # LDI 0x05
        0x12, 0xF1, 0x00,  # STA GPIO_DIR (output bits 0 and 2)
        0x10, 0x04,        # LDI 0x04
        0x12, 0xF0, 0x00,  # STA GPIO_DATA (set bit 2)
        0x13, 0xF1, 0x00,  # LDA GPIO_DIR
        0x12, 0xFE, 0x03,  # STA 0x3FE
        0x13, 0xF0, 0x00,  # LDA GPIO_DATA
        0x12, 0xFF, 0x03,  # STA 0x3FF
        0x10, 0x01,        # LDI 0x01
        0x12, 0xF0, 0x00,  # STA GPIO_DATA (set bit 0, clear bit 2)
        0x15, 0xF0, 0x00,  # JMP 0x0F0 (execute LDI 0x5A; HLT from SRAM)
    ]
    for byte in program:
        await send_uart_byte(dut, byte)
    await FallingEdge(dut.clk)
    assert int(dut.uio_oe.value) == 0

    # Pin samples during GPIO_DATA read: bit 2 driven high, bits 5 and 7 high externally.
    dut.uio_in.value = 0xA4
    dut.ui_in.value = START
    await FallingEdge(dut.clk)
    dut.ui_in.value = 1
    saw_first_output = False
    for _ in range(120):
        await FallingEdge(dut.clk)
        if int(dut.uio_oe.value) == 0x05 and int(dut.uio_out.value) == 0x04:
            saw_first_output = True
        if int(dut.uo_out.value) & 1:
            break
    else:
        assert False, "GPIO program did not halt"

    assert saw_first_output
    assert int(dut.uio_oe.value) == 0x05
    assert int(dut.uio_out.value) == 0x01
    dut.ui_in.value = 0
    await FallingEdge(dut.clk)
    assert int(dut.uo_out.value) == 0x5A

    dut.rst_n.value = 0
    await FallingEdge(dut.clk)
    assert int(dut.uio_oe.value) == 0
    assert int(dut.uio_out.value) == 0
    dut.rst_n.value = 1

    dut.ui_in.value = BANKSEL
    dut.uio_in.value = 0xF
    await FallingEdge(dut.clk)
    for offset, expected in ((0x3E, 0x05), (0x3F, 0xA4)):
        dut.ui_in.value = offset
        await FallingEdge(dut.clk)
        assert int(dut.uo_out.value) == expected
