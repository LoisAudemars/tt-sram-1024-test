# CPU and SRAM simulation

Run these commands from the repository root with Python 3 and Icarus Verilog installed.

```sh
cd test
python3 -m pip install -r requirements.txt
make -B
```

The tests exercise the SRAM host interface across all 1,024 addresses and load and run a CPU program through the Tiny Tapeout pins.

## Gate-level simulation

After hardening the design, copy the IHP unpowered netlist into the test directory. Set `PDK_ROOT` to the directory containing `ihp-sg13g2`.

```sh
cp ../runs/wokwi/final/nl/tt_um_loisaudemars_8bit_cpu.nl.v gate_level_netlist.v
make -B GATES=yes
```

Open the simulation waveform with `gtkwave tb.fst tb.gtkw`.
