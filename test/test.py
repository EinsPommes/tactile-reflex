# SPDX-License-Identifier: Apache-2.0
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles


async def send(dut, nbits, data):
    dut.ui_in.value = 0b000  # CS low folgt unten
    cs, sck, mosi = 0, 0, 0

    def pins():
        dut.ui_in.value = (cs << 2) | (mosi << 1) | sck

    cs = 0; pins(); await ClockCycles(dut.clk, 4)
    for i in range(nbits - 1, -1, -1):
        mosi = (data >> i) & 1; pins(); await ClockCycles(dut.clk, 2)
        sck = 1; pins(); await ClockCycles(dut.clk, 4)
        sck = 0; pins(); await ClockCycles(dut.clk, 2)
    await ClockCycles(dut.clk, 4)
    cs = 1; pins(); await ClockCycles(dut.clk, 12)


async def sample(dut, a, b, c, d):
    await send(dut, 40, (0x01 << 32) | (d << 24) | (c << 16) | (b << 8) | a)


@cocotb.test()
async def test_slip(dut):
    cocotb.start_soon(Clock(dut.clk, 20, unit="ns").start())
    dut.ena.value = 1
    dut.uio_in.value = 0
    dut.ui_in.value = 0b100  # CS_N high
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 4)

    for _ in range(4):
        await sample(dut, 5, 5, 5, 5)
    assert (int(dut.uo_out.value) & 0b11) == 0

    for _ in range(6):
        await sample(dut, 60, 62, 61, 60)
    assert int(dut.uo_out.value) & 1 == 1       # contact
    assert (int(dut.uo_out.value) >> 1) & 1 == 0  # kein Fehlalarm

    await sample(dut, 90, 35, 85, 40)
    assert (int(dut.uo_out.value) >> 1) & 1 == 1  # slip_reflex

    for _ in range(20):
        await sample(dut, 60, 62, 61, 60)
    assert (int(dut.uo_out.value) >> 1) & 1 == 0
