"""Run the CPU2000 RTL locally and serve the AetherForge simulator."""

import argparse
import json
import shutil
import subprocess
import tempfile
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlsplit


HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
SRAM = "RM_IHPSG13_1P_1024x8_c2_bm_bist"
MODELS = ROOT / "test" / "models"
MAX_BYTES = 1024
MAX_CYCLES = 100_000
DEFAULT_CYCLES = 256


class SimulationError(Exception):
    pass


def run_tool(command, directory, timeout):
    try:
        result = subprocess.run(
            command, cwd=directory, capture_output=True, text=True, timeout=timeout
        )
    except FileNotFoundError as error:
        raise SimulationError(f"{command[0]} is required on PATH.") from error
    except subprocess.TimeoutExpired as error:
        raise SimulationError(f"{command[0]} timed out.") from error
    if result.returncode:
        raise SimulationError((result.stderr + result.stdout).strip() or f"{command[0]} failed.")
    return result.stdout


def read_value(token):
    return None if any(char in token.lower() for char in "xz") else int(token, 16)


def simulate(program, cycles=DEFAULT_CYCLES, gpio=0, vcd=None):
    if not 1 <= len(program) <= MAX_BYTES:
        raise ValueError(f"Program must contain 1 to {MAX_BYTES} bytes.")
    if not 1 <= cycles <= MAX_CYCLES:
        raise ValueError(f"Cycle limit must be between 1 and {MAX_CYCLES}.")
    if not 0 <= gpio <= 255:
        raise ValueError("GPIO input must be an unsigned byte.")

    # Match the RTL regression: compile the behavioral SRAM model in place of the black box.
    sources = sorted(path for path in (ROOT / "src").glob("*.v") if path.stem != SRAM)
    with tempfile.TemporaryDirectory(prefix="aetherforge-") as directory:
        work = Path(directory)
        (work / "program.mem").write_text("".join(f"{byte:02X}\n" for byte in program))
        run_tool([
            "iverilog", "-g2012", "-DFUNCTIONAL", "-s", "rtl_tb", "-o", "cpu.vvp",
            *sources, MODELS / "RM_IHPSG13_1P_core_behavioral_bm_bist.v",
            MODELS / f"{SRAM}.v", HERE / "rtl_tb.v",
        ], work, timeout=20)
        command = ["vvp", "cpu.vvp", f"+bytes={len(program)}", f"+cycles={cycles}", f"+gpio={gpio:02x}"]
        if vcd is not None:
            command.append("+wave")
        output = run_tool(command, work, timeout=60)

        trace, final = [], None
        for line in filter(str.strip, output.splitlines()):
            tag, *tokens = line.split()
            if tag == "SIM_GPIO":
                trace.append([int(tokens[0]), *map(read_value, tokens[1:])])
            elif tag == "SIM_RESULT":
                final = tokens
        if final is None:
            raise SimulationError("The simulation finished without a CPU result.")
        run_cycles = int(final[0])
        halted, pc, ir, acc, zero, carry, outputs, direction, pins = map(read_value, final[1:])
        memory = [
            read_value(line.strip()) for line in (work / "sram.mem").read_text().splitlines()
            if line.strip() and not line.startswith("//")
        ]
        if len(memory) != MAX_BYTES:
            raise SimulationError("The SRAM dump must contain 1024 bytes.")
        if vcd is not None:
            shutil.copyfile(work / "wave.vcd", vcd)

    status = "cycle_limit" if halted != 1 else "halted" if ir == 0xFF else "invalid_opcode"
    return dict(
        status=status, cycles=run_cycles, pc=pc, ir=ir, acc=acc, zero=zero, carry=carry,
        output=outputs, direction=direction, pins=pins, trace=trace, memory=memory,
    )


class StudioHandler(BaseHTTPRequestHandler):
    def reply(self, status, body, content_type):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def json_reply(self, status, data):
        self.reply(status, json.dumps(data).encode(), "application/json")

    def do_GET(self):
        if urlsplit(self.path).path not in ("/", "/aetherforge.html"):
            self.send_error(HTTPStatus.NOT_FOUND)
            return
        self.reply(HTTPStatus.OK, (HERE / "aetherforge.html").read_bytes(), "text/html; charset=utf-8")

    def do_POST(self):
        url = urlsplit(self.path)
        if url.path != "/simulate":
            self.send_error(HTTPStatus.NOT_FOUND)
            return
        try:
            if self.headers.get_content_type() != "application/octet-stream":
                raise ValueError("Send the assembled program as raw binary.")
            length = int(self.headers.get("Content-Length", "0"))
            if not 1 <= length <= MAX_BYTES:
                raise ValueError(f"Program must contain 1 to {MAX_BYTES} bytes.")
            options = parse_qs(url.query)
            cycles = int(options.get("cycles", [DEFAULT_CYCLES])[0])
            gpio = int(options.get("gpio", ["0"])[0], 0)
            program = self.rfile.read(length)
            if len(program) != length:
                raise ValueError("Incomplete program upload.")
            result = simulate(program, cycles, gpio)
        except ValueError as error:
            self.json_reply(HTTPStatus.BAD_REQUEST, {"error": str(error)})
        except SimulationError as error:
            self.json_reply(HTTPStatus.INTERNAL_SERVER_ERROR, {"error": str(error)})
        else:
            self.json_reply(HTTPStatus.OK, result)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("program", nargs="?", type=Path, help="run an exported .bin instead of serving the IDE")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--cycles", type=int, default=DEFAULT_CYCLES)
    parser.add_argument("--gpio", type=lambda value: int(value, 0), default=0)
    parser.add_argument("--vcd", type=Path, help="write a waveform for a .bin run")
    args = parser.parse_args()
    if args.program:
        try:
            print(json.dumps(simulate(args.program.read_bytes(), args.cycles, args.gpio, args.vcd)))
        except (OSError, ValueError, SimulationError) as error:
            parser.exit(1, f"{error}\n")
    else:
        with HTTPServer(("127.0.0.1", args.port), StudioHandler) as server:
            print(f"AetherForge simulation: http://127.0.0.1:{server.server_port}", flush=True)
            try:
                server.serve_forever()
            except KeyboardInterrupt:
                pass


if __name__ == "__main__":
    main()
