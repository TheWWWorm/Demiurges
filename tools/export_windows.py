#!/usr/bin/env python3
"""Export a complete Windows game folder for package_windows.ps1.

Pass both --template and --sdk-runtime for the patched NVIDIA/AMD build.
Only pinned SDK DLLs and their matching licences are copied.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import tempfile

from audit_pack import audit
from export_mobile import godot_licenses, run_checked, stage_project

ROOT = Path(__file__).resolve().parents[1]


def copy_sdk(runtime, output):
    nvidia = json.loads((ROOT / 'tools/engine/streamline-sdk.json').read_text())
    amd = json.loads((ROOT / 'tools/engine/fsr-sdk.json').read_text())
    files = []
    for name in nvidia['runtime']:
        files.append((runtime / name, Path(name), nvidia['files']['bin/x64/' + name]))
    for name in ('license.txt', '3rd-party-licenses.md', 'external/ngx-sdk/license.txt',
                 'bin/x64/nvngx_dlss.license.txt', 'bin/x64/reflex.license.txt'):
        source = runtime / 'licenses/NVIDIA' / name
        if not source.exists():
            source = runtime / 'streamline-licenses' / name
        files.append((source, Path('licenses/NVIDIA') / name, nvidia['files'][name]))
    for name in amd['runtime']:
        files.append((runtime / name, Path(name), amd['files']['Kits/FidelityFX/signedbin/' + name]))
    for original, name in amd['licenses'].items():
        files.append((runtime / 'licenses/AMD-FidelityFX' / name, Path('licenses/AMD-FidelityFX') / name, amd['files'][original]))
    for source, relative, expected in files:
        with source.open('rb') as stream:
            if hashlib.file_digest(stream, 'sha256').hexdigest() != expected:
                raise SystemExit(f'SDK file does not match the pinned release: {source}')
        destination = output / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--template', type=Path)
    parser.add_argument('--sdk-runtime', type=Path)
    args = parser.parse_args()
    if bool(args.template) != bool(args.sdk_runtime):
        parser.error('Use --template and --sdk-runtime together for the graphics SDK build.')
    output = args.output.resolve()
    if output == ROOT or output.is_relative_to(ROOT / 'game'):
        parser.error('Keep build output outside game sources.')
    if output.exists() and any(output.iterdir()):
        parser.error('Use an empty output directory so old runtime DLLs cannot enter the package.')
    output.mkdir(parents=True, exist_ok=True)
    godot = str(Path(args.godot).resolve())
    with tempfile.TemporaryDirectory(prefix='demiurges-windows-export-') as scratch:
        stage = Path(scratch) / 'game'
        stage_project(ROOT / 'game', stage)
        if args.template:
            presets = stage / 'export_presets.cfg'
            text = presets.read_text(encoding='utf-8')
            text = text.replace('[preset.3]\n', '[preset.3]\ncustom_features="graphics_sdk"\n')
            start = text.index('[preset.3.options]')
            end = text.index('[preset.4]', start)
            options = re.sub(r'custom_template/release="[^"]*"',
                             'custom_template/release=' + json.dumps(args.template.resolve().as_posix()), text[start:end])
            presets.write_text(text[:start] + options + text[end:], encoding='utf-8')
        run_checked([godot, '--headless', '--path', stage, '--editor', '--import', '--quit'])
        run_checked([godot, '--headless', '--path', stage, '--export-release', 'Windows Desktop', output / 'Demiurges.exe'])
        for name in ('LICENSE.md', 'THIRD_PARTY_NOTICES.md'):
            shutil.copyfile(ROOT / name, output / name)
        (output / 'tools').mkdir(exist_ok=True)
        for name in ('import_game.py', 'prepare_game_data.py'):
            shutil.copyfile(ROOT / 'tools' / name, output / 'tools' / name)
        (output / 'licenses').mkdir(exist_ok=True)
        for license_file in (ROOT / 'licenses').glob('*.txt'):
            shutil.copyfile(license_file, output / 'licenses' / license_file.name)
        godot_licenses(godot, output / 'licenses/GODOT_LICENSES.txt', None)
        if args.sdk_runtime:
            copy_sdk(args.sdk_runtime.resolve(), output)
        count, problems = audit(output / 'Demiurges.pck')
        if problems:
            raise SystemExit('Pack audit failed:\n' + '\n'.join(problems))
        print(f'Windows export ready: {output} ({count} audited pack entries)')


if __name__ == '__main__':
    main()
