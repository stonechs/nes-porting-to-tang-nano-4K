#!/usr/bin/env python3
"""Send focused-window keyboard state to the Tang Nano 4K USER1 controller."""

from __future__ import annotations

import argparse
import ctypes
import subprocess
import sys
import time
import tkinter as tk
from pathlib import Path
from tkinter import messagebox


DEFAULT_DLL = Path(
    r"C:\Gowin\Gowin_V1.9.11.03_Education_x64\Programmer\bin\ftd2xx.dll"
)
IR_USER1 = 0x42
OP_SET_PAD_STATE = 0x07
TITLE = "Tang Nano 4K NES 虚拟手柄"

KEY_BITS = {
    "z": 0,
    "x": 1,
    "space": 2,
    "Return": 3,
    "Up": 4,
    "Down": 5,
    "Left": 6,
    "Right": 7,
}


class FTDI:
    """Small D2XX binding for the board's FTDI channel A."""

    def __init__(self, dll_path: Path, channel: int) -> None:
        self.dll = ctypes.WinDLL(str(dll_path))
        self.handle = ctypes.c_void_p()
        self._declare()
        self._check(self.dll.FT_Open(channel, ctypes.byref(self.handle)), "FT_Open")

    def _declare(self) -> None:
        d = self.dll
        d.FT_Open.argtypes = [ctypes.c_int, ctypes.POINTER(ctypes.c_void_p)]
        d.FT_Open.restype = ctypes.c_ulong
        d.FT_Close.argtypes = [ctypes.c_void_p]
        d.FT_Close.restype = ctypes.c_ulong
        d.FT_ResetDevice.argtypes = [ctypes.c_void_p]
        d.FT_ResetDevice.restype = ctypes.c_ulong
        d.FT_Purge.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
        d.FT_Purge.restype = ctypes.c_ulong
        d.FT_SetBitMode.argtypes = [ctypes.c_void_p, ctypes.c_ubyte, ctypes.c_ubyte]
        d.FT_SetBitMode.restype = ctypes.c_ulong
        d.FT_SetLatencyTimer.argtypes = [ctypes.c_void_p, ctypes.c_ubyte]
        d.FT_SetLatencyTimer.restype = ctypes.c_ulong
        d.FT_SetTimeouts.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong]
        d.FT_SetTimeouts.restype = ctypes.c_ulong
        d.FT_Write.argtypes = [
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_ulong,
            ctypes.POINTER(ctypes.c_ulong),
        ]
        d.FT_Write.restype = ctypes.c_ulong
        d.FT_Read.argtypes = [
            ctypes.c_void_p,
            ctypes.c_void_p,
            ctypes.c_ulong,
            ctypes.POINTER(ctypes.c_ulong),
        ]
        d.FT_Read.restype = ctypes.c_ulong
        d.FT_GetQueueStatus.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_ulong)]
        d.FT_GetQueueStatus.restype = ctypes.c_ulong

    @staticmethod
    def _check(status: int, operation: str) -> None:
        if status:
            raise RuntimeError(f"{operation} failed with FT_STATUS={status}")

    def call(self, name: str, *args: object) -> None:
        self._check(getattr(self.dll, name)(self.handle, *args), name)

    def write(self, data: bytes) -> None:
        buffer = ctypes.create_string_buffer(data)
        written = ctypes.c_ulong()
        self.call("FT_Write", buffer, len(data), ctypes.byref(written))
        if written.value != len(data):
            raise RuntimeError(f"FT_Write short write: {written.value}/{len(data)}")

    def queue_size(self) -> int:
        count = ctypes.c_ulong()
        self.call("FT_GetQueueStatus", ctypes.byref(count))
        return count.value

    def read(self, size: int) -> bytes:
        buffer = ctypes.create_string_buffer(size)
        received = ctypes.c_ulong()
        self.call("FT_Read", buffer, size, ctypes.byref(received))
        return buffer.raw[: received.value]

    def close(self) -> None:
        if self.handle:
            self._check(self.dll.FT_Close(self.handle), "FT_Close")
            self.handle = ctypes.c_void_p()


def read_responses(dev: FTDI, expected: int, timeout: float = 1.0) -> bytes:
    deadline = time.monotonic() + timeout
    response = bytearray()
    while len(response) < expected and time.monotonic() < deadline:
        queued = dev.queue_size()
        if queued:
            response.extend(dev.read(min(queued, expected - len(response))))
        else:
            time.sleep(0.002)
    if len(response) != expected:
        raise TimeoutError(
            f"MPSSE response timeout: expected {expected} byte(s), got {len(response)}"
        )
    return bytes(response)


def send_mpsse(dev: FTDI, command: bytes, expected_rx: int = 0) -> bytes:
    dev.write(command + b"\x87")
    if expected_rx:
        return read_responses(dev, expected_rx)
    time.sleep(0.005)
    queued = dev.queue_size()
    if queued:
        raise RuntimeError(f"Unexpected MPSSE response: {dev.read(queued).hex(' ')}")
    return b""


def configure_mpsse(dev: FTDI, tck_hz: int = 1_000_000) -> None:
    dev.call("FT_ResetDevice")
    dev.call("FT_Purge", 3)
    dev.call("FT_SetTimeouts", 1000, 1000)
    dev.call("FT_SetLatencyTimer", 2)
    dev.call("FT_SetBitMode", 0, 0)
    time.sleep(0.02)
    dev.call("FT_SetBitMode", 0, 2)
    dev.write(b"\xAA\x87")
    deadline = time.monotonic() + 0.8
    sync = bytearray()
    while time.monotonic() < deadline:
        queued = dev.queue_size()
        if queued:
            sync.extend(dev.read(queued))
            if b"\xFA\xAA" in sync:
                break
        time.sleep(0.005)
    if b"\xFA\xAA" not in sync:
        raise RuntimeError("MPSSE sync failed, expected FA AA")
    dev.call("FT_Purge", 3)

    divisor = round(60_000_000 / (2 * tck_hz) - 1)
    if not 0 <= divisor <= 0xFFFF:
        raise ValueError("TCK frequency is outside the supported range")
    dev.write(
        b"\x8A\x97\x8D\x85\x86"
        + divisor.to_bytes(2, "little")
        + b"\x80\x08\x0B\x87"
    )


def tap_reset(dev: FTDI) -> None:
    send_mpsse(dev, b"\x4B\x04\x1F\x4B\x00\x00")


def select_ir(dev: FTDI, instruction: int) -> None:
    send_mpsse(dev, b"\x4B\x03\x03")
    send_mpsse(dev, bytes((0x1B, 0x06, instruction & 0x7F, 0x4B, 0x00, 0x01)))
    send_mpsse(dev, b"\x4B\x01\x01")


def encode_pad_token(state: int) -> bytes:
    token = pad_token(state)
    command = bytearray(b"\x4B\x02\x01")
    for index in range(4):
        command.extend((0x1B, 0x07, (token >> (index * 8)) & 0xFF))
    command.extend((0x6B, 0x00, (((token >> 32) & 1) << 7) | 1))
    command.extend(b"\x4B\x01\x01")
    for _ in range(4):
        command.extend(b"\x4B\x07\x00")
    return bytes(command)


def pad_token(state: int) -> int:
    if not 0 <= state <= 0xFF:
        raise ValueError("pad state must fit in 8 bits")
    return (1 << 32) | (OP_SET_PAD_STATE << 24) | state


def send_pad_state(dev: FTDI, state: int) -> None:
    # The final sampled TMS bit is drained, then 32 idle TCKs allow the
    # USER1 mailbox handshake to complete before another token is sent.
    send_mpsse(dev, encode_pad_token(state), expected_rx=1)


def key_state(pressed: set[str]) -> int:
    value = 0
    for key in pressed:
        value |= 1 << KEY_BITS[key]
    return value


class VirtualController:
    def __init__(self, root: tk.Tk, dev: FTDI) -> None:
        self.root = root
        self.dev = dev
        self.pressed: set[str] = set()
        self.sent_state: int | None = None
        self.label = tk.StringVar(value="按住方向键、Z、X、空格或 Enter")
        tk.Label(root, textvariable=self.label, padx=24, pady=18).pack()
        tk.Label(
            root,
            text="Z=A  X=B  空格=Select  Enter=Start",
            padx=16,
            pady=8,
        ).pack()
        tk.Label(root, text="方向键控制方向。窗口失焦时自动松开。", padx=16, pady=8).pack()

        root.bind("<KeyPress>", self.on_key_down)
        root.bind("<KeyRelease>", self.on_key_up)
        root.bind("<FocusOut>", self.on_focus_out)
        root.bind("<Escape>", self.on_escape)
        root.protocol("WM_DELETE_WINDOW", self.close)
        root.focus_force()
        self.transmit(0)

    def transmit(self, state: int) -> None:
        if state == self.sent_state:
            return
        try:
            send_pad_state(self.dev, state)
        except Exception as exc:
            self.label.set(f"JTAG 发送失败：{exc}")
            self.root.after(0, self.close)
            return
        self.sent_state = state
        self.label.set(f"Player 1 输入：0x{state:02X}")

    def update_state(self) -> None:
        self.transmit(key_state(self.pressed))

    def on_key_down(self, event: tk.Event) -> str | None:
        key = event.keysym.lower() if len(event.keysym) == 1 else event.keysym
        if key == "Escape":
            self.close()
            return "break"
        if key in KEY_BITS:
            self.pressed.add(key)
            self.update_state()
            return "break"
        return None

    def on_key_up(self, event: tk.Event) -> str | None:
        key = event.keysym.lower() if len(event.keysym) == 1 else event.keysym
        if key in KEY_BITS:
            self.pressed.discard(key)
            self.update_state()
            return "break"
        return None

    def on_focus_out(self, _event: tk.Event) -> None:
        self.pressed.clear()
        self.update_state()

    def on_escape(self, _event: tk.Event) -> str:
        self.close()
        return "break"

    def close(self) -> None:
        try:
            send_pad_state(self.dev, 0)
        except Exception:
            pass
        self.dev.close()
        self.root.destroy()


def launch_windowed() -> bool:
    """Let a console launcher exit without hiding a shared terminal."""
    exe = Path(sys.executable)
    if sys.platform != "win32" or exe.name.lower() != "python.exe":
        return False
    pythonw = exe.with_name("pythonw.exe")
    if not pythonw.is_file():
        raise FileNotFoundError(f"找不到无控制台解释器：{pythonw}")
    subprocess.Popen(
        [str(pythonw), "-B", str(Path(__file__).resolve()), *sys.argv[1:]],
        creationflags=subprocess.CREATE_NO_WINDOW,
    )
    return True


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ftd2xx", type=Path, default=DEFAULT_DLL)
    parser.add_argument("--channel", type=int, choices=(0, 1), default=0)
    args = parser.parse_args()
    dev = None
    try:
        if launch_windowed():
            return 0
        if not args.ftd2xx.is_file():
            raise FileNotFoundError(f"找不到 FTD2XX DLL：{args.ftd2xx}")
        dev = FTDI(args.ftd2xx, args.channel)
        configure_mpsse(dev)
        tap_reset(dev)
        select_ir(dev, IR_USER1)
        root = tk.Tk()
        root.title(TITLE)
        root.resizable(False, False)
        VirtualController(root, dev)
        root.mainloop()
    except Exception as exc:
        if dev is not None:
            dev.close()
        messagebox.showerror(TITLE, f"虚拟手柄启动失败。\n{exc}")
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
