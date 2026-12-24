#!/usr/bin/env python3
"""Make the macOS release package from the ZIP Godot exported.

  python3 tools/package_macos.py build/macos/Demiurges.zip Demiurges-0.49.2-macos-universal.zip

Works on any system. The app is copied from ZIP to ZIP without being unpacked,
so its signature and executable permission stay intact; the first-start readme,
licenses and import tools are added beside it.
"""
import argparse
from pathlib import Path
import shutil
import sys
import zipfile

ROOT = Path(__file__).resolve().parent.parent
APP = "Demiurges.app/Contents/"
README = "README - macOS.txt"


def package(export, output):
    if output.resolve() == export.resolve():
        raise ValueError("the package needs a different name than the export")
    with zipfile.ZipFile(export) as archive:
        entries = {entry.filename: entry for entry in archive.infolist()}
    program = entries.get(APP + "MacOS/Demiurges")
    if program is None:
        raise ValueError("the export has no Demiurges.app")
    if not (program.external_attr >> 16) & 0o111:
        raise ValueError("the program lost its executable permission; use Godot's own ZIP")
    if APP + "_CodeSignature/CodeResources" not in entries:
        raise ValueError("the app is not signed; check the export log for CodeSign errors")
    extras = {README: ROOT / "docs/macos_first_start.txt"}
    for name in ("LICENSE.md", "THIRD_PARTY_NOTICES.md", "tools/import_game.py", "tools/prepare_game_data.py"):
        extras[name] = ROOT / name
    for path in sorted((ROOT / "licenses").glob("*.txt")):
        extras[f"licenses/{path.name}"] = path
    output.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(export, output)
    with zipfile.ZipFile(output, "a", zipfile.ZIP_DEFLATED) as archive:
        for name, path in extras.items():
            archive.write(path, name)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("export", type=Path, help="the ZIP exported by Godot")
    parser.add_argument("output", type=Path, help="the package to write")
    args = parser.parse_args()
    try:
        package(args.export, args.output)
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        print(f"macOS packaging failed: {error}", file=sys.stderr)
        return 1
    print(args.output)
    return 0


if __name__ == "__main__":
    sys.exit(main())
