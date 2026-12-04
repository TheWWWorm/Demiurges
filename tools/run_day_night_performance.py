"""Run the map benchmark and sample memory from the actual Godot process.

Godot's Windows console executable launches the engine as a separate process;
PERF_START supplies OS.get_process_id(), rather than the wrapper PID.
"""
import argparse
import csv
import ctypes
from ctypes import wintypes
import json
import os
from pathlib import Path
import shutil
import subprocess
import time

ROOT = Path(__file__).resolve().parents[1]


class ProcessMemory(ctypes.Structure):
    _fields_ = [("cb", wintypes.DWORD), ("PageFaultCount", wintypes.DWORD)] + [
        (name, ctypes.c_size_t) for name in (
            "PeakWorkingSetSize", "WorkingSetSize", "QuotaPeakPagedPoolUsage",
            "QuotaPagedPoolUsage", "QuotaPeakNonPagedPoolUsage",
            "QuotaNonPagedPoolUsage", "PagefileUsage", "PeakPagefileUsage",
            "PrivateUsage",
        )
    ]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True)
    parser.add_argument("--name", required=True)
    parser.add_argument("--script", default="../tools/day_night_performance_check.gd")
    parser.add_argument("--project-root", type=Path, default=ROOT)
    parser.add_argument("--output-dir", type=Path, default=ROOT / "build/night-cycle-performance")
    parser.add_argument("--profiles", type=Path, default=ROOT / "build/night-lighting-review/appdata/Godot/app_userdata/Etherlords Duel/profiles.json")
    parser.add_argument("args", nargs=argparse.REMAINDER)
    opts = parser.parse_args()
    if os.name != "nt":
        parser.error("The process memory sampler currently requires Windows")
    if not opts.name.replace("-", "").replace("_", "").isalnum():
        parser.error("name must contain only letters, numbers, hyphens or underscores")
    project_root = opts.project_root.resolve()
    if not (project_root / "game/project.godot").is_file():
        parser.error("project-root must contain game/project.godot")
    folder = opts.output_dir.resolve()
    folder.mkdir(parents=True, exist_ok=True)
    appdata = folder / "appdata" / opts.name
    profile_copy = appdata / "Godot/app_userdata/Etherlords Duel/profiles.json"
    profile_copy.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(opts.profiles, profile_copy)
    env = os.environ.copy()
    env["APPDATA"] = str(appdata)
    log_path = folder / f"{opts.name}.log"
    report_path = folder / f"{opts.name}.json"
    memory_path = folder / f"{opts.name}-process-memory.csv"
    args = opts.args[1:] if opts.args[:1] == ["--"] else opts.args
    command = [opts.godot, "--path", "game", "--rendering-method", "forward_plus",
               "--rendering-driver", "vulkan", "--script", opts.script,
               "--", "--render", f"--report={report_path}", *args]
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    psapi = ctypes.WinDLL("psapi", use_last_error=True)
    kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    psapi.GetProcessMemoryInfo.argtypes = [wintypes.HANDLE, ctypes.POINTER(ProcessMemory), wintypes.DWORD]
    psapi.GetProcessMemoryInfo.restype = wintypes.BOOL
    process_handle = None
    actual_pid = None
    with log_path.open("w", encoding="utf-8") as log, memory_path.open("w", newline="", encoding="utf-8") as memory:
        writer = csv.DictWriter(memory, fieldnames=["unix", "pid", "private_bytes", "working_set_bytes", "peak_working_set_bytes"])
        writer.writeheader()
        launch = {"command": command, "project_root": str(project_root), "appdata": str(appdata),
                  "profiles": str(opts.profiles.resolve()), "start_unix": time.time()}
        (folder / f"{opts.name}-launch.json").write_text(json.dumps(launch, indent=2), encoding="utf-8")
        process = subprocess.Popen(command, cwd=project_root, env=env, stdout=log, stderr=subprocess.STDOUT)
        print(json.dumps({"launcher_pid": process.pid, "log": str(log_path), "report": str(report_path)}), flush=True)
        try:
            while process.poll() is None:
                if actual_pid is None:
                    for line in log_path.read_text(encoding="utf-8", errors="replace").splitlines():
                        if line.startswith("PERF_START "):
                            actual_pid = int(json.loads(line.removeprefix("PERF_START "))["pid"])
                            process_handle = kernel.OpenProcess(0x0400 | 0x0010, False, actual_pid)
                            if not process_handle:
                                raise OSError(ctypes.get_last_error(), "Cannot inspect benchmark process")
                            print(json.dumps({"engine_pid": actual_pid, "memory": str(memory_path)}), flush=True)
                            break
                if process_handle:
                    counters = ProcessMemory()
                    counters.cb = ctypes.sizeof(counters)
                    if psapi.GetProcessMemoryInfo(process_handle, ctypes.byref(counters), counters.cb):
                        writer.writerow({"unix": time.time(), "pid": actual_pid, "private_bytes": counters.PrivateUsage,
                                         "working_set_bytes": counters.WorkingSetSize, "peak_working_set_bytes": counters.PeakWorkingSetSize})
                        memory.flush()
                time.sleep(1)
        finally:
            if process_handle:
                kernel.CloseHandle(process_handle)
        code = process.wait()
    content = log_path.read_text(encoding="utf-8", errors="replace")
    if "SCRIPT ERROR:" in content or "SHADER ERROR:" in content or "Parse Error:" in content:
        code = 1
    print(json.dumps({"exit_code": code, "engine_pid": actual_pid, "log": str(log_path)}), flush=True)
    return code


if __name__ == "__main__":
    raise SystemExit(main())
