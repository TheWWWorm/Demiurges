"""Rebuild only the approved combat-model changes for every shipping platform.

Run with Python from any directory. Uses the locally verified Zig/NDK installs;
outputs are staged before installation so an active Godot cannot lock the build.
"""
import hashlib
import importlib.util
import json
from pathlib import Path
import struct
import subprocess

ROOT = Path(__file__).resolve().parents[3]
EVIDENCE = Path(__file__).resolve().parent
ZIG = ROOT / "build/audit-fixes/worktrees/native/build/tools/zig/ziglang/zig.exe"
NDK = ROOT / "build/audit-fixes/toolchains/android-ndk-r30"
spec = importlib.util.spec_from_file_location("native_build", ROOT / "game/native/build.py")
builder = importlib.util.module_from_spec(spec)
spec.loader.exec_module(builder)
source = builder.HERE / "el_duel_brain.c"
source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
builder.BIN = ROOT / "build/audit-fixes/native-approved-release"
builder.BIN.mkdir(parents=True, exist_ok=True)
commands, output = [], []

def run(command):
    args = [str(part) for part in command]
    commands.append(args)
    print("BUILD " + " ".join(args), flush=True)
    result = subprocess.run(args, capture_output=True, text=True, encoding="utf-8", errors="replace")
    output.append("COMMAND " + " ".join(args) + "\n" + result.stdout + result.stderr)
    if result.stdout or result.stderr:
        print(result.stdout + result.stderr, flush=True)
    result.check_returncode()

builder.run = run
for platform in ("windows", "linux", "macos"):
    builder.PLATFORMS[platform](str(ZIG), str(NDK), "el_duel_brain")
clang = NDK / "toolchains/llvm/prebuilt/windows-x86_64/bin/clang.exe"
for arch, target in (("arm64", "aarch64-linux-android24"), ("x86_64", "x86_64-linux-android24")):
    builder.run([clang, "--target=" + target, *builder.FLAGS, "-fPIC", "-s",
                 "-Wl,-z,max-page-size=16384", "-o",
                 builder.BIN / ("libel_duel_brain.android." + arch + ".so"), source, "-lm"])
assert hashlib.sha256(source.read_bytes()).hexdigest() == source_hash, "Source changed during build"

artifacts = {}
for path in sorted(builder.BIN.glob("*el_duel_brain*")):
    if path.suffix not in (".dll", ".so", ".dylib"):
        continue
    data = path.read_bytes()
    assert str(builder.HERE).encode() not in data and b"/home/" not in data and b"/tmp/" not in data
    item = {"sha256": hashlib.sha256(data).hexdigest(), "bytes": len(data), "magic": data[:4].hex()}
    if path.suffix == ".dll":
        assert data[:2] == b"MZ"
        pe = struct.unpack_from("<I", data, 0x3c)[0]
        assert data[pe:pe+4] == b"PE\x00\x00" and struct.unpack_from("<H", data, pe+4)[0] == 0x8664
        item["architectures"] = ["x86_64"]
    elif path.suffix == ".dylib":
        magic, count = struct.unpack_from(">II", data)
        assert magic == 0xcafebabe and count == 2
        arches = []
        for index in range(count):
            cpu, subtype, offset, size, alignment = struct.unpack_from(">IIIII", data, 8 + 20*index)
            assert data[offset:offset+4] == b"\xcf\xfa\xed\xfe" and offset + size <= len(data)
            arches.append({0x01000007: "x86_64", 0x0100000c: "arm64"}[cpu])
        assert set(arches) == {"x86_64", "arm64"}
        item["architectures"] = arches
    else:
        assert data[:6] == b"\x7fELF\x02\x01"
        machine = struct.unpack_from("<H", data, 18)[0]
        item["architectures"] = [{62: "x86_64", 183: "arm64"}[machine]]
        if ".android." in path.name:
            phoff = struct.unpack_from("<Q", data, 32)[0]
            stride, count = struct.unpack_from("<HH", data, 54)
            alignments = [struct.unpack_from("<Q", data, phoff + i*stride + 48)[0]
                          for i in range(count) if struct.unpack_from("<I", data, phoff + i*stride)[0] == 1]
            assert alignments and all(value >= 16384 for value in alignments)
            item["load_segment_alignment"] = alignments
            item["android_16kb_compatible"] = True
    artifacts["game/native/bin/" + path.name] = item
assert len(artifacts) == 5
log = "\n".join(output)
result = {
    "source_sha256": source_hash, "abi": 13,
    "zig": subprocess.check_output([ZIG, "version"], text=True).strip(),
    "ndk": "r30", "clang": subprocess.check_output([clang, "--version"], text=True).splitlines()[0],
    "staging_folder": str(builder.BIN), "flags": builder.FLAGS,
    "warnings": [line for line in log.splitlines() if "warning:" in line],
    "commands": commands, "artifacts": artifacts,
    "runtime_scope": "Windows x86_64 is exercised by Godot. Linux, macOS and Android are cross-built and structurally checked; no target-device execution is claimed."
}
(EVIDENCE / "approved-native-build.log").write_text(log, encoding="utf-8")
(EVIDENCE / "approved-native-builds.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
print(json.dumps(result, indent=2), flush=True)
