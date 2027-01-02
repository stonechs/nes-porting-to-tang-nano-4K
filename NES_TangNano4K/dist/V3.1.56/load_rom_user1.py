#!/usr/bin/env python3
"""USER1 transport and NROM conversion for nes_flash.py. Import only."""

from __future__ import annotations

from pathlib import Path
import struct
import time

from tangnano4k_d2xx_user1_scan import (
    configure,
    scan_user1,
    send,
    tap_reset,
)
from tangnano4k_gpio_jtag_loopback import DEFAULT_DLL, FTDI

IR_USER1 = 0x42
IR_USER2 = 0x43
RAM_BYTES = 73736
MAX_COMMAND_BYTES = 3500
INTER_SCAN_IDLE_TCKS = 32

OP_SET_ADDR = 0x01
OP_WRITE = 0x02
OP_READ = 0x03
OP_HOLD_SERV = 0x04
OP_RESUME_SERV = 0x05
OP_READ_DATA_END = 0x06

STATUS_OVERFLOW = 1 << 0
STATUS_ADDRESS_ERROR = 1 << 1
STATUS_WB_ERROR = 1 << 2
STATUS_BUSY = 1 << 3
STATUS_SERV_HOLD = 1 << 4
STATUS_WRITE_MODE = 1 << 5
STATUS_READ_MODE = 1 << 6


def ines_to_payload(data: bytes) -> bytes:
    """Convert a supported iNES Mapper 0 file to the 4K USER1 memory layout."""
    if len(data) < 16 or data[:4] != b"NES\x1a":
        raise ValueError("invalid iNES header (expected NES\\x1A and 16 bytes)")
    prg_banks, chr_banks, flags6, flags7 = data[4:8]
    if flags7 & 0x0C == 0x08:
        raise ValueError("NES 2.0 is not supported")
    mapper = (flags6 >> 4) | (flags7 & 0xF0)
    if mapper != 0:
        raise ValueError(f"Mapper {mapper} is not supported; this bitstream supports Mapper 0 only")
    if flags6 & 0x04:
        raise ValueError("iNES trainers are not supported")
    if flags6 & 0x08:
        raise ValueError("four-screen mirroring is not supported")
    if prg_banks not in (1, 2) or chr_banks not in (0, 1):
        raise ValueError("Mapper 0 requires 16 or 32 KiB PRG and 0 or 8 KiB CHR")
    prg_size, chr_size = prg_banks * 16384, chr_banks * 8192
    expected = 16 + prg_size + chr_size
    if len(data) != expected:
        raise ValueError(f"iNES size mismatch: header requires {expected} bytes, got {len(data)}")
    prg = data[16:16 + prg_size]
    chr_data = data[16 + prg_size:expected] if chr_banks else bytes(8192)
    # MMC0 reads PRG address bits [14:0]. Fill the loader's 64 KiB PRG
    # region with repetitions so 16 KiB NROM also mirrors at $C000.
    prg_region = prg * (65536 // prg_size)
    # Encode the fields consumed by the 4K Mapper 0 core.
    flags = 0
    flags |= (int(chr_banks == 0) << 15) | ((flags6 & 1) << 14)
    flags |= int(prg_banks == 2) << 8
    return prg_region + chr_data + struct.pack("<II", flags, 0x4C53454E)


def load_image(path: Path) -> tuple[bytes, int]:
    """Load iNES (.nes) or a prepared raw USER1 payload (.bin)."""
    image_path = path.expanduser().resolve(strict=True)
    if not image_path.is_file():
        raise ValueError(f"image is not a regular file: {image_path}")
    data = image_path.read_bytes()
    input_bytes = len(data)
    if image_path.suffix.lower() == ".nes":
        data = ines_to_payload(data)
    if not data:
        raise ValueError("input payload is empty")
    if len(data) > RAM_BYTES:
        raise ValueError(f"input is {len(data)} bytes; USER1 payload limit is {RAM_BYTES}")
    aligned = (len(data) + 3) & ~3
    return data.ljust(aligned, b"\0"), input_bytes


def control_token(opcode: int, parameter: int = 0) -> int:
    if not 0 <= opcode <= 0xFF:
        raise ValueError("opcode must fit in 8 bits")
    if not 0 <= parameter < (1 << 24):
        raise ValueError("control parameter must fit in 24 bits")
    return (1 << 32) | (opcode << 24) | parameter


def data_token(word: int = 0) -> int:
    if not 0 <= word <= 0xFFFFFFFF:
        raise ValueError("data word must fit in 32 bits")
    return word


def encode_scan(token: int, sample_word: bool = False) -> tuple[bytes, int]:
    """Build one independent DR scan; returns MPSSE bytes and expected RX size.

    BL702 accepts the already board-used TMS+read command (0x6B), but not the
    TMS output-only variant. Therefore the final token bit is shifted with
    0x6B and its one sampled TDO bit is drained for every scan.
    """
    if not 0 <= token < (1 << 33):
        raise ValueError("token must be exactly 33 bits")
    low = token & 0xFFFFFFFF
    final_bit = (token >> 32) & 1
    command = bytearray(b"\x4B\x02\x01")  # Idle -> Capture-DR -> Shift-DR
    for index in range(4):
        value = (low >> (index * 8)) & 0xFF
        if sample_word:
            # Seven data bits per operation match the known BL702 packing:
            # sampled TDO is returned in bits 1..7 of its response byte.
            command.extend((0x3B, 0x06, value & 0x7F))
            command.extend((0x3B, 0x00, value >> 7))
        else:
            command.extend((0x1B, 0x07, value))
    command.extend((0x6B, 0x00, (final_bit << 7) | 1))
    command.extend(b"\x4B\x01\x01")  # Exit1-DR -> Update-DR -> Idle
    # Give the asynchronous req/ack, Wishbone cycle, and 24-bit serial +4
    # time to settle before the next scan. This is open-loop JTAG RTI clocking,
    # not host-side token acknowledgement or a per-token USB wait.
    remaining_idle = INTER_SCAN_IDLE_TCKS
    while remaining_idle:
        clocks = min(remaining_idle, 8)  # MPSSE TMS commands support at most 8 bits
        command.extend((0x4B, clocks - 1, 0x00))
        remaining_idle -= clocks
    return bytes(command), (9 if sample_word else 1)


def decode_scan_word(response: bytes) -> int:
    """Decode the V3 PPU-clocked USER1 scan, including its final bit."""
    if len(response) != 9:
        raise ValueError(f"sampled scan needs 9 MPSSE response bytes, got {len(response)}")
    word = 0
    response_index = 0
    for byte_index in range(4):
        seven = (response[response_index] >> 1) & 0x7F
        response_index += 1
        one = (response[response_index] >> 7) & 0x01
        response_index += 1
        value = seven | (one << 7)
        word |= value << (byte_index * 8)
    # V3 samples the first bit one position late. The final scan bit
    # carries the original bit 31.
    return (word >> 1) | (((response[8] >> 7) & 1) << 31)


def scan_batch(tokens: list[tuple[int, bool]], max_command_bytes: int = MAX_COMMAND_BYTES):
    """Yield batches of complete scans with their response layout."""
    commands = bytearray()
    rx_sizes: list[int] = []
    descriptors: list[bool] = []
    for token, sample in tokens:
        encoded, rx_size = encode_scan(token, sample)
        if commands and len(commands) + len(encoded) + 1 > max_command_bytes:
            commands.append(0x87)  # SEND_IMMEDIATE at each USB batch boundary
            yield bytes(commands), tuple(rx_sizes), tuple(descriptors)
            commands.clear()
            rx_sizes.clear()
            descriptors.clear()
        commands.extend(encoded)
        rx_sizes.append(rx_size)
        descriptors.append(sample)
    if commands:
        commands.append(0x87)
        yield bytes(commands), tuple(rx_sizes), tuple(descriptors)


def read_responses(dev: FTDI, expected: int, timeout: float = 3.0) -> bytes:
    deadline = time.monotonic() + timeout
    response = bytearray()
    while len(response) < expected and time.monotonic() < deadline:
        queued = dev.queue_size()
        if queued:
            response.extend(dev.read_exact_queued(min(queued, expected - len(response))))
        else:
            time.sleep(0.001)
    if len(response) != expected:
        raise TimeoutError(f"MPSSE response timeout: expected {expected}, got {len(response)}")
    return bytes(response)


def transfer_scans(dev: FTDI, tokens: list[tuple[int, bool]]) -> list[int | None]:
    results: list[int | None] = []
    for command, rx_sizes, sampled in scan_batch(tokens):
        dev.write(command)
        raw = read_responses(dev, sum(rx_sizes))
        cursor = 0
        for size, decode in zip(rx_sizes, sampled, strict=True):
            chunk = raw[cursor:cursor + size]
            cursor += size
            results.append(decode_scan_word(chunk) if decode else None)
    return results


def read_status(dev: FTDI) -> int:
    select_ir(dev, IR_USER2)
    values = [scan_user1(dev, 0) for _ in range(8)]
    return int.from_bytes(bytes(values), "little") & 0xFF


def select_ir(dev: FTDI, instruction: int) -> None:
    send(dev, b"\x4B\x03\x03")
    send(dev, bytes((0x1B, 0x06, instruction & 0x7F, 0x4B, 0x00, 0x01)))
    send(dev, b"\x4B\x01\x01")


def status_errors(status: int) -> list[str]:
    errors = []
    if status & STATUS_OVERFLOW:
        errors.append("OVERFLOW")
    if status & STATUS_ADDRESS_ERROR:
        errors.append("ADDRESS_ERROR")
    if status & STATUS_WB_ERROR:
        errors.append("WB_ERROR")
    if status & STATUS_BUSY:
        errors.append("BUSY")
    return errors


def check_status(dev: FTDI, expected_hold: bool, where: str) -> int:
    status = read_status(dev)
    print(f"{where}_USER2=0x{status:02X}")
    errors = status_errors(status)
    if errors:
        raise RuntimeError(f"{where}: FPGA status error(s): {', '.join(errors)}")
    if bool(status & STATUS_SERV_HOLD) != expected_hold:
        raise RuntimeError(f"{where}: unexpected SERV_HOLD state (USER2=0x{status:02X})")
    return status


def send_tokens(dev: FTDI, tokens: list[int]) -> None:
    transfer_scans(dev, [(token, False) for token in tokens])


def read_words(dev: FTDI, count: int) -> list[int]:
    if count < 1:
        raise ValueError("at least one word is required")
    tokens = [(data_token(), True) for _ in range(count - 1)]
    tokens.append((control_token(OP_READ_DATA_END), True))
    values = transfer_scans(dev, tokens)
    return [int(value) for value in values if value is not None]


if __name__ == "__main__":
    raise SystemExit("V3.1.51: use py -3.12 nes_flash.py load game.nes or py -3.12 nes_flash.py install game.nes")
