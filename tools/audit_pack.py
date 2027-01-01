#!/usr/bin/env python3
"""Check that an unencrypted Godot 4 engine pack has only allowlisted entries."""
import argparse
import hashlib
from pathlib import Path
import re
import struct
import subprocess

ALLOWED = re.compile(
    r"^(?:res://)?(?:"
    r"(?:src|addons/godot_pathtracer)/[^\n]+\.(?:gd|gdc|gd\.remap|gdshader|gdshader\.remap|gdshaderinc)|"
    r"scenes/[^\n]+\.(?:tscn|tscn\.remap)|\.godot/[^\n]+|project\.binary|icon\.(?:svg|png)(?:\.import)?|"
    r"assets/branding/(?:(?:splash|splash-graphics)\.png(?:\.import)?|icon\.ico|vendors/[a-z-]+\.png\.import|vendors/nvidia-geforce-rtx\.tres\.remap)|"
    r"assets/allods/ability-symbols\.png(?:\.import)?|"
    r"assets/arena/(?:draft-arena|kinet-(?:ashlar|door|limestone|market|metals-stone|roof-glass))\.webp(?:\.import)?|"
    r"assets/blazon/el1_(?:extra|starter)_logos\.png(?:\.import)?|"
    r"assets/expedition/[a-z0-9-]+\.webp(?:\.import)?|"
    r"assets/ui/gibberling-run\.webp(?:\.import)?|"
    r"assets/ui/(?:research-resource|astronomical-event)\.png(?:\.import)?|"
    r"assets/sky_masks/(?:mask_manifest\.json|masks/[a-z0-9_]+-sky-mask\.png\.import)|"
    r"assets/widescreen/etherlords(?:(?:-ii)?-main-menu-frame|-ii-(?:victory|defeat)|-(?:good|evil)-result)-overlay\.png(?:\.import)?|"
    r"native/el_(?:lzma|discord|assets|lua|duel_brain|battle|path_trace)\.gdextension|native/models/realesr-general-x4v3\.bin|puzzles/(?:el[12]|fr)\.json|"
    r"campaigns/allods/(?:(?:campaign|kit|hides|strings|lines|voices)\.json|maps/[a-z0-9_]+\.(?:json|scp)|voices/(?:en|ru)/[A-Z0-9_]+\.voice))$"
)
GAME_DATA = re.compile(r"\.(res|mmp|fig|mod|anm|bon|reg|cpg|sobj|bik|wav|ogg|mp3|exe|dll|etherpack|eipack|elpack)$", re.I)
# Godot's own binary copies of text resources (.tres) in an export.
GODOT_EXPORTED = re.compile(r"^\.godot/exported/\d+/export-[0-9a-f]{32}-[\w-]+\.(?:res|scn)$")
PRIVATE = re.compile(rb"/(?:home|Users)/[^/\s\x00]+/|\.local_profiles\.json\x00?\s*[:=]|(?:FUN|DAT|LAB|PTR|SUB)_[0-9a-fA-F]{6,}")


def entries(path):
    data = path.read_bytes()
    if len(data) < 40:
        raise ValueError("Truncated pack header")
    magic, version, major, minor, patch, flags, base, directory = struct.unpack_from("<4sIIIIIQQ", data)
    if magic != b"GDPC" or flags & ~2 or version not in (3, 4):
        raise ValueError("Expected an unencrypted, non-sparse Godot 4 PCK format 3 or 4")
    count = struct.unpack_from("<I", data, directory)[0]
    offset = directory + 4
    if count > 10000:
        raise ValueError("Unexpected entry count")
    for _ in range(count):
        length = struct.unpack_from("<I", data, offset)[0]
        offset += 4
        name = data[offset:offset + length].rstrip(b"\0").decode()
        offset += length
        start, size = struct.unpack_from("<QQ", data, offset)
        checksum = data[offset + 16:offset + 32]
        entry_flags = struct.unpack_from("<I", data, offset + 32)[0]
        offset += 36
        if base + start + size > len(data):
            raise ValueError(f"Out-of-range entry: {name}")
        payload = data[base + start:base + start + size]
        if entry_flags or hashlib.md5(payload).digest() != checksum:
            raise ValueError(f"Unsupported flags or checksum mismatch: {name}")
        yield name, payload


# Files the game reads at run time from res:// outside the script and scene
# folders (ELPuzzles reads res://puzzles/<edition>.json). The allowlist above
# only permits them; this list makes their absence an error.
REQUIRED = ("project.binary", "puzzles/el1.json", "puzzles/el2.json")


def _name(entry):
    return entry[len("res://"):] if entry.startswith("res://") else entry


def missing(path, required=REQUIRED):
    """Required files that the pack lacks."""
    names = {_name(name) for name, _ in entries(path)}
    return [name for name in required if name not in names]


def missing_in_apk(path, required=REQUIRED):
    """Required files an Android package lacks: Godot keeps them under
    assets/, or in an embedded pack."""
    import tempfile
    import zipfile
    with zipfile.ZipFile(path) as package:
        names = set(package.namelist())
        packs = [name for name in names if name.startswith("assets/") and name.endswith(".pck")]
        if packs:
            with tempfile.TemporaryDirectory() as folder:
                target = Path(folder) / "game.pck"
                target.write_bytes(package.read(packs[0]))
                return missing(target, required)
    return [name for name in required if "assets/" + name not in names]


def decompress_script(payload):
    # Windows release builders need not install a separate zstd executable.
    # Python 3.14 supplies this module; older Python can use the small wheel.
    try:
        from compression import zstd
        return zstd.decompress(payload)
    except ImportError:
        pass
    try:
        import zstandard
        return zstandard.ZstdDecompressor().decompress(payload)
    except ImportError:
        pass
    try:
        return subprocess.run(['zstd', '-dc'], input=payload, capture_output=True, check=True).stdout
    except FileNotFoundError as error:
        raise RuntimeError('Pack auditing needs zstd or the Python zstandard package (python -m pip install zstandard).') from error


def audit(path):
    problems, count = [], 0
    for name, payload in entries(path):
        count += 1
        if name == "menu/diamanda.scn":
            # Only the finished desktop scene is approved for distribution.
            if hashlib.sha256(payload).hexdigest() != "eee41903e7c62460af8486d2a8359b5a05513e6f5524129d4ce8670a241982df":
                problems.append(f"Unrecognized menu scene: {name}")
        elif not ALLOWED.fullmatch(name) or ".." in name.split("/"):
            problems.append(f"Unexpected entry: {name}")
        if (GAME_DATA.search(name) and not GODOT_EXPORTED.match(name)) or "profiles.json" in name or "/tools/" in name:
            problems.append(f"Private/content entry: {name}")
        if payload[:4] == b"GDSC":
            size = struct.unpack_from("<I", payload, 8)[0]
            payload = payload[12:] if size == 0 else decompress_script(payload[12:])
            payload = payload.replace(b"\0", b"") + bytes(b ^ 0xb6 for b in payload).replace(b"\0", b"")
        if PRIVATE.search(payload):
            problems.append(f"Private research/path marker: {name}")
    problems += [f"Missing required entry: {name}" for name in missing(path)]
    return count, problems


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    args = parser.parse_args()
    count, problems = audit(args.pack)
    for problem in problems:
        print(problem)
    print(f"Pack audit: {count} entries, {len(problems)} problems")
    raise SystemExit(bool(problems))


if __name__ == "__main__":
    main()
