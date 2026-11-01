"""Capture the official Z300 calibration-sheet discharge lifecycle."""

from __future__ import annotations

import hashlib
import json
import os
import threading
import time
from pathlib import Path
from typing import Any, Final

import lldb


CONTROL_WRITE_SYMBOL: Final[str] = "_ZN6CIOUSB12ControlWriteEtjPhj"
BULK_WRITE_SYMBOL: Final[str] = "_ZN6CIOUSB9BulkWriteEPvRj"
ADF_EJECT_SYMBOL: Final[str] = "_ZN5CAsic13AdfEjectPaperEv"
MOVE_ADF_SYMBOL: Final[str] = "_ZN5CAsic7MoveAdfEib"
CAPTURE_DIRECTORY_ENVIRONMENT_KEY: Final[str] = "IVRATO_Z300_VENDOR_EJECT_CAPTURE_DIR"
CCD_SHEETFED_CALIBRATION_STACK_NAME: Final[str] = (
    "CScan::CCDSheetfedCalibration()"
)
DO_CALIBRATION_STACK_NAME: Final[str] = "CScanApi::DoCalibration(tagSCANAPI_SOURCE)"
MOVE_ADF_STACK_NAME: Final[str] = "CAsic::MoveAdf(int, bool)"
ADF_EJECT_STACK_NAME: Final[str] = "CAsic::AdfEjectPaper()"
M21U_EJECT_DISTANCE: Final[int] = 6_500

_capture_lock = threading.Lock()
_capture_enabled = False
_capture_sequence = 0
_movement_sequence = 0


def begin_eject_capture(
    frame: lldb.SBFrame,
    breakpoint_location: lldb.SBBreakpointLocation,
    internal_dictionary: dict[str, Any],
) -> bool:
    """
    Z300 Vendor Eject Capture - Begin Eject Capture.

    Args:
        frame: Frame.
        breakpoint_location: Breakpoint location.
        internal_dictionary: Internal dictionary.

    Returns:
        False so the process continues.

    Since:
        1.0.0
    """
    del breakpoint_location
    del internal_dictionary

    global _capture_enabled

    with _capture_lock:
        _capture_enabled = True
        _write_record(
            {
                "kind": "adf_eject_begin",
                "stack": _stack_names(frame),
            }
        )

    return False


def capture_control_write(
    frame: lldb.SBFrame,
    breakpoint_location: lldb.SBBreakpointLocation,
    internal_dictionary: dict[str, Any],
) -> bool:
    """
    Z300 Vendor Eject Capture - Capture Control Write.

    Args:
        frame: Frame.
        breakpoint_location: Breakpoint location.
        internal_dictionary: Internal dictionary.

    Returns:
        False so the process continues.

    Since:
        1.0.0
    """
    del breakpoint_location
    del internal_dictionary

    global _capture_enabled

    with _capture_lock:
        if _capture_enabled is False:
            return False

        stack_names = _stack_names(frame)
        if _is_eject_lifecycle_stack(stack_names) is False:
            _capture_enabled = False
            return False

        process = frame.GetThread().GetProcess()
        value = frame.FindRegister("w1").GetValueAsUnsigned() & 0xFFFF
        payload_length = frame.FindRegister("w2").GetValueAsUnsigned()
        payload_address = frame.FindRegister("x3").GetValueAsUnsigned()
        index = frame.FindRegister("w4").GetValueAsUnsigned() & 0xFFFF_FFFF
        payload = _read_memory(process, payload_address, payload_length)

        _write_record(
            {
                "kind": "control_write",
                "value": value,
                "index": index,
                "length": payload_length,
                "payload_hex": payload.hex(),
                "stack": stack_names,
            }
        )

    return False


def capture_bulk_write(
    frame: lldb.SBFrame,
    breakpoint_location: lldb.SBBreakpointLocation,
    internal_dictionary: dict[str, Any],
) -> bool:
    """
    Z300 Vendor Eject Capture - Capture Bulk Write.

    Args:
        frame: Frame.
        breakpoint_location: Breakpoint location.
        internal_dictionary: Internal dictionary.

    Returns:
        False so the process continues.

    Since:
        1.0.0
    """
    del breakpoint_location
    del internal_dictionary

    global _capture_enabled

    with _capture_lock:
        if _capture_enabled is False:
            return False

        stack_names = _stack_names(frame)
        if _is_eject_lifecycle_stack(stack_names) is False:
            _capture_enabled = False
            return False

        process = frame.GetThread().GetProcess()
        payload_address = frame.FindRegister("x1").GetValueAsUnsigned()
        length_address = frame.FindRegister("x2").GetValueAsUnsigned()
        length_data = _read_memory(process, length_address, 4)
        payload_length = int.from_bytes(length_data, byteorder="little")
        payload = _read_memory(process, payload_address, payload_length)
        payload_name = _write_payload(payload)

        _write_record(
            {
                "kind": "bulk_write",
                "length": payload_length,
                "sha256": hashlib.sha256(payload).hexdigest(),
                "payload_file": payload_name,
                "stack": stack_names,
            }
        )

    return False


def capture_move_adf(
    frame: lldb.SBFrame,
    breakpoint_location: lldb.SBBreakpointLocation,
    internal_dictionary: dict[str, Any],
) -> bool:
    """
    Z300 Vendor Eject Capture - Capture Move ADF.

    Args:
        frame: Frame.
        breakpoint_location: Breakpoint location.
        internal_dictionary: Internal dictionary.

    Returns:
        False so the process continues.

    Since:
        1.0.0
    """
    del breakpoint_location
    del internal_dictionary

    global _capture_enabled

    with _capture_lock:
        distance = frame.FindRegister("w1").GetValueAsUnsigned()
        reverse = frame.FindRegister("w2").GetValueAsUnsigned() & 0x01
        stack_names = _stack_names(frame)

        _write_movement_record(
            {
                "kind": "move_adf_observed",
                "distance": distance,
                "reverse": reverse,
                "stack": stack_names,
            }
        )

        is_m21u_sheetfed_eject = (
            distance == M21U_EJECT_DISTANCE
            and reverse == 0
            and CCD_SHEETFED_CALIBRATION_STACK_NAME in stack_names
        )
        if _capture_enabled is False and is_m21u_sheetfed_eject:
            _capture_enabled = True
            _write_record(
                {
                    "kind": "sheetfed_eject_begin",
                    "distance": distance,
                    "reverse": reverse,
                    "stack": stack_names,
                }
            )
            return False

        if _capture_enabled is False:
            return False

        _write_record(
            {
                "kind": "move_adf",
                "distance": distance,
                "reverse": reverse,
                "stack": stack_names,
            }
        )

    return False


def __lldb_init_module(debugger: lldb.SBDebugger, _: dict[str, Any]) -> None:
    """
    Z300 Vendor Eject Capture - LLDB Initialization.

    Args:
        debugger: Debugger.
        _: Internal dictionary.

    Since:
        1.0.0
    """
    callback_prefix = "z300_vendor_eject_capture"
    breakpoint_callbacks = [
        (
            ADF_EJECT_SYMBOL,
            f"{callback_prefix}.begin_eject_capture",
        ),
        (
            CONTROL_WRITE_SYMBOL,
            f"{callback_prefix}.capture_control_write",
        ),
        (
            BULK_WRITE_SYMBOL,
            f"{callback_prefix}.capture_bulk_write",
        ),
        (
            MOVE_ADF_SYMBOL,
            f"{callback_prefix}.capture_move_adf",
        ),
    ]

    target = debugger.GetSelectedTarget()
    if target.IsValid() is False:
        raise RuntimeError("Create the ePhoto target before importing this script.")

    for breakpoint_symbol, breakpoint_callback in breakpoint_callbacks:
        breakpoint = target.BreakpointCreateByName(breakpoint_symbol)
        if breakpoint.IsValid() is False:
            raise RuntimeError(
                f"Unable to create breakpoint for {breakpoint_symbol}."
            )

        callback_result = breakpoint.SetScriptCallbackFunction(breakpoint_callback)
        if callback_result is not None and callback_result.Success() is False:
            error_description = callback_result.GetCString()
            raise RuntimeError(
                f"Unable to attach {breakpoint_callback} to {breakpoint_symbol}: "
                f"{error_description}"
            )

    capture_directory = _capture_directory()
    print(f"Z300 vendor eject capture armed: {capture_directory}")


def _capture_directory() -> Path:
    capture_directory_raw = os.environ.get(CAPTURE_DIRECTORY_ENVIRONMENT_KEY)
    if capture_directory_raw is None or capture_directory_raw == "":
        raise RuntimeError(
            f"Set {CAPTURE_DIRECTORY_ENVIRONMENT_KEY} before loading the capture script."
        )

    capture_directory = Path(capture_directory_raw)
    capture_directory.mkdir(parents=True, exist_ok=True)
    return capture_directory


def _read_memory(
    process: lldb.SBProcess,
    address: int,
    length: int,
) -> bytes:
    if length == 0:
        return b""

    if length < 0:
        raise ValueError(f"Memory length must not be negative: {length}")

    error = lldb.SBError()
    payload = process.ReadMemory(address, length, error)
    if error.Success() is False:
        error_description = error.GetCString()
        raise RuntimeError(
            f"Unable to read {length} bytes at 0x{address:X}: {error_description}"
        )
    return payload


def _stack_names(frame: lldb.SBFrame) -> list[str]:
    stack_names: list[str] = []
    thread = frame.GetThread()
    frame_limit = min(thread.GetNumFrames(), 24)
    for frame_index in range(frame_limit):
        stack_frame = thread.GetFrameAtIndex(frame_index)
        stack_name = stack_frame.GetFunctionName()
        if stack_name is not None:
            stack_names.append(stack_name)
    return stack_names


def _is_eject_lifecycle_stack(stack_names: list[str]) -> bool:
    lifecycle_stack_names = {
        ADF_EJECT_STACK_NAME,
        CCD_SHEETFED_CALIBRATION_STACK_NAME,
        DO_CALIBRATION_STACK_NAME,
        MOVE_ADF_STACK_NAME,
    }
    return any(stack_name in lifecycle_stack_names for stack_name in stack_names)


def _write_payload(payload: bytes) -> str:
    global _capture_sequence

    payload_name = f"bulk-{_capture_sequence:06d}.bin"
    payload_path = _capture_directory() / payload_name
    payload_path.write_bytes(payload)
    return payload_name


def _write_record(record: dict[str, Any]) -> None:
    global _capture_sequence

    record["sequence"] = _capture_sequence
    record["monotonic_nanoseconds"] = time.monotonic_ns()
    _capture_sequence += 1

    records_path = _capture_directory() / "eject.jsonl"
    record_json = json.dumps(record, separators=(",", ":"), sort_keys=True)
    with records_path.open("a", encoding="utf-8") as records_file:
        records_file.write(record_json)
        records_file.write("\n")


def _write_movement_record(record: dict[str, Any]) -> None:
    global _movement_sequence

    record["sequence"] = _movement_sequence
    record["monotonic_nanoseconds"] = time.monotonic_ns()
    _movement_sequence += 1

    records_path = _capture_directory() / "movements.jsonl"
    record_json = json.dumps(record, separators=(",", ":"), sort_keys=True)
    with records_path.open("a", encoding="utf-8") as records_file:
        records_file.write(record_json)
        records_file.write("\n")
