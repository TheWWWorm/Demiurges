#!/usr/bin/env python3
"""Export the engine for the browser or Android with Godot 4.8.

The output holds the engine only; players import their own game files.

  python3 tools/export_mobile.py web --output build/web
  python3 tools/export_mobile.py android --output build/android [--sdk DIR] [--java DIR] [--release]

Web: besides Godot's export, the page needs the local-file bridge in web/
(files.js and its workers), a service worker, icons and the cross-origin
isolation headers. Serve the result over HTTPS (or localhost) with
Cross-Origin-Opener-Policy: same-origin and Cross-Origin-Embedder-Policy:
require-corp; tools/serve_web.py does this locally.

Android: needs the Android SDK (--sdk or ANDROID_HOME) and a JDK (--java or
JAVA_HOME). A debug export signs with Godot's debug keystore. A release
export uses the release keystore configured in Godot's export credentials.
"""
import argparse
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import audit_pack  # noqa: E402
import prepare_web_host  # noqa: E402

LICENSE_SCRIPT = '''extends SceneTree
func _initialize():
 var file = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
 file.store_string(Engine.get_license_text())
 var info = Engine.get_license_info()
 for name in info:
  file.store_string("\\n\\n" + name + "\\n" + str(info[name]) + "\\n")
 file.close()
 quit()
'''
ICON_SCRIPT = '''extends SceneTree
func _initialize():
 for size in [192, 512]:
  var img = Image.load_from_file(OS.get_cmdline_user_args()[0])
  img.resize(size, size, Image.INTERPOLATE_LANCZOS)
  img.save_png(OS.get_cmdline_user_args()[1].path_join("icon-%d.png" % size))
 quit()
'''
WEB_FILES = ('storage.js', 'files.js', 'data-worker.js', 'installer-worker.js')
# The page mounts the player's stored files into the engine's file system, so
# the engine module must expose it. Godot's loader keeps it private otherwise.
FS_HOOK = 'Module["copyToFS"]=GodotFS.copy_to_fs'
NOTICES = ('LICENSE.md', 'THIRD_PARTY_NOTICES.md')
HEADERS = '''# Served by static hosts that read _headers (Cloudflare Workers assets, Pages, Netlify).
# The local-file bridge needs SharedArrayBuffer, so every page must be cross-origin isolated.
/*
  X-Content-Type-Options: nosniff
  Referrer-Policy: no-referrer
  Cross-Origin-Opener-Policy: same-origin
  Cross-Origin-Embedder-Policy: require-corp
  Cross-Origin-Resource-Policy: same-origin

/*.wasm
  Content-Type: application/wasm

# The shell and the service worker must be revalidated, so a new export is picked up.
/
  Cache-Control: no-cache

/index.html
  Cache-Control: no-cache

/service-worker.js
  Cache-Control: no-cache

# The wiki (tools/build_wiki.py) is plain articles: revalidated, and allowed nothing but its own files.
/wiki/*
  Cache-Control: no-cache
  Content-Security-Policy: default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'
'''


def read(path):
    return path.read_text(encoding='utf-8')


def write(path, text):
    # The same bytes on every system: Windows would write CRLF and its own code page.
    path.write_text(text, encoding='utf-8', newline='\n')


def run_checked(command, **kwargs):
    print('$', ' '.join(str(c) for c in command), flush=True)
    result = subprocess.run([str(c) for c in command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                            encoding='utf-8', errors='replace', **kwargs)
    print(result.stdout, end='', flush=True)
    result.check_returncode()
    # Godot may return success despite a script or export error.
    if re.search(r'(?m)^(?:SCRIPT )?ERROR:', result.stdout):
        raise RuntimeError('Godot reported an error; see the output above.')
    return result.stdout


# Folders the game reads at run time; puzzles/ holds the puzzle catalogs
# (ELPuzzles reads res://puzzles/<edition>.json).
STAGED_DIRS = ('src', 'addons', 'scenes', 'web', 'native', 'assets', 'puzzles', 'campaigns')
STAGED_FILES = ('project.godot', 'export_presets.cfg', 'icon.png')
# Text the page loads. A Windows checkout may hold it with CRLF line endings,
# which git turns back into LF on commit: the published bytes would then
# differ from the hashed ones. Staged copies are written with LF.
TEXT_SUFFIXES = {'.html', '.js', '.webmanifest'}


def stage_project(project, stage):
    stage.mkdir()
    for name in STAGED_DIRS:
        if not (project / name).is_dir():
            raise SystemExit(f'{project / name} is missing; the export needs it.')
        shutil.copytree(project / name, stage / name, ignore=shutil.ignore_patterns('*.import', '__pycache__'))
    for name in STAGED_FILES:
        shutil.copyfile(project / name, stage / name)
    for path in (stage / 'web').rglob('*'):
        if path.is_file() and path.suffix in TEXT_SUFFIXES:
            path.write_bytes(path.read_bytes().replace(b'\r\n', b'\n'))


def notices_dir(project):
    for candidate in (project, project.parent):
        if all((candidate / name).is_file() for name in NOTICES) and (candidate / 'licenses').is_dir():
            return candidate
    raise SystemExit('LICENSE.md, THIRD_PARTY_NOTICES.md and licenses/ were not found next to the project.')


def godot_licenses(godot, target, env):
    with tempfile.TemporaryDirectory(prefix='demiurges-licenses-') as folder:
        script = pathlib.Path(folder) / 'licenses.gd'
        write(script, LICENSE_SCRIPT)
        run_checked([godot, '--headless', '--script', script, '--', target], env=env)


def android_notices(stage, notices, godot, env):
    """Embed the distribution notices in the package without changing the game."""
    target = stage / 'src/release_licenses'
    target.mkdir()
    names = []
    for source in [notices / name for name in NOTICES] + sorted((notices / 'licenses').glob('*.txt')):
        name = source.stem + '.txt'
        shutil.copyfile(source, target / name)
        names.append(name)
    godot_licenses(godot, target / 'GODOT_LICENSES.txt', env)
    names.append('GODOT_LICENSES.txt')
    presets = stage / 'export_presets.cfg'
    blocks = re.split(r'(?=\[preset\.\d+\]\n)', read(presets))
    matches = 0
    for index, block in enumerate(blocks):
        if re.search(r'^name="Android"$', block, re.M):
            existing = re.search(r'^include_filter="([^"]*)"$', block, re.M)
            filters = [value.strip() for value in existing[1].split(',') if value.strip()]
            filters += ['src/release_licenses/' + name for name in names]
            blocks[index] = block[:existing.start()] + 'include_filter=' + json.dumps(','.join(dict.fromkeys(filters))) + block[existing.end():]
            matches += 1
    if matches != 1:
        raise SystemExit('Expected one Android preset.')
    write(presets, ''.join(blocks))


def settings_name(godot):
    """Godot keeps the editor settings of each minor version in a file of their own."""
    version = re.search(r'(?m)^(\d+\.\d+)\.', subprocess.check_output([str(godot), '--version'], text=True))
    if not version:
        raise SystemExit(f'{godot} did not tell its version.')
    return f'editor_settings-{version[1]}.tres'


def android_settings(temp, sdk, java, name, env):
    """Point an isolated copy of Godot's editor settings at the SDK and JDK."""
    if os.name == 'nt':
        # Settings and export templates share one folder on Windows, so the installed settings are used as they are.
        config = pathlib.Path(env['APPDATA']) / 'Godot' / name
        settings = read(config) if config.exists() else ''
        if not all(re.search(rf'^export/android/{key} = ".+"$', settings, re.M) for key in ('android_sdk_path', 'java_sdk_path')):
            raise SystemExit(f'Set the Android SDK and Java SDK paths in Godot (Editor Settings > Export > Android): {config}')
        return
    config = pathlib.Path(env.get('XDG_CONFIG_HOME', pathlib.Path.home() / '.config')) / 'godot' / name
    settings = read(config) if config.exists() else '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n'
    for key, value in (('android_sdk_path', sdk), ('java_sdk_path', java)):
        if not value:
            continue
        line = 'export/android/' + key + ' = ' + json.dumps(str(pathlib.Path(value).resolve()))
        pattern = '^export/android/' + key + ' = .*?$'
        settings = re.sub(pattern, line, settings, flags=re.M) if re.search(pattern, settings, flags=re.M) else settings + line + '\n'
    folder = temp / 'config/godot'
    folder.mkdir(parents=True)
    write(folder / name, settings)
    env['XDG_CONFIG_HOME'] = str(folder.parent)


def finish_web(stage, output, notices, godot, env):
    index = output / 'index.js'
    script = read(index)
    if script.count(FS_HOOK) != 1:
        raise SystemExit('This Godot web template is not supported: its file system hook was not found.')
    write(index, script.replace(FS_HOOK, FS_HOOK + ';Module["ELFS"]=FS'))
    for name in WEB_FILES:
        shutil.copyfile(stage / 'web' / name, output / name)
    with tempfile.TemporaryDirectory(prefix='demiurges-icons-') as folder:
        icon_script = pathlib.Path(folder) / 'icons.gd'
        write(icon_script, ICON_SCRIPT)
        run_checked([godot, '--headless', '--script', icon_script, '--', stage / 'icon.png', output], env=env)
    manifest = {'id': './', 'name': 'Demiurges', 'short_name': 'Demiurges', 'start_url': './', 'scope': './',
                'display': 'standalone', 'orientation': 'landscape', 'background_color': '#0f1118',
                'theme_color': '#0f1118', 'icons': [{'src': f'icon-{size}.png', 'sizes': f'{size}x{size}',
                                                      'type': 'image/png', 'purpose': 'any'} for size in (192, 512)]}
    write(output / 'manifest.webmanifest', json.dumps(manifest, indent=2) + '\n')
    for name in NOTICES:
        shutil.copyfile(notices / name, output / name)
    (output / 'licenses').mkdir(exist_ok=True)
    for source in sorted((notices / 'licenses').glob('*.txt')):
        if source.name != 'GODOT_LICENSES.txt':
            shutil.copyfile(source, output / 'licenses' / source.name)
    godot_licenses(godot, output / 'GODOT_LICENSES.txt', env)
    write(output / '_headers', HEADERS)
    # Hashed last, once every file is final.
    write_service_worker(read(stage / 'web/service-worker.js'), output)
    check_pack(output / 'index.pck')


def write_service_worker(template, output):
    """Write service-worker.js with the hash and size of every file it caches,
    then check the written folder against it."""
    # The service worker caches exactly these files and reuses unchanged ones
    # (same SHA-256) from the previous version.
    for path in output.iterdir():
        if path.is_file() and path.suffix in TEXT_SUFFIXES:
            path.write_bytes(path.read_bytes().replace(b'\r\n', b'\n'))
    files = sorted(p.name for p in output.iterdir() if p.is_file() and p.suffix in
                   prepare_web_host.CACHED_SUFFIXES and p.name != 'service-worker.js')
    digest, manifest = hashlib.sha256(), {}
    for name in files:
        data = (output / name).read_bytes()
        digest.update(data)
        manifest[name] = {'sha256': hashlib.sha256(data).hexdigest(), 'size': len(data)}
    worker = template.replace('\r\n', '\n').replace('@BUILD@', digest.hexdigest()[:20]).replace('@FILES@', json.dumps(manifest, indent=0))
    (output / 'service-worker.js').write_bytes(worker.encode())
    problems = prepare_web_host.verify_manifest(output)
    if problems:
        raise SystemExit('The service worker manifest does not match the export:\n  ' + '\n  '.join(problems))
    return manifest


def check_pack(pack):
    """Fail when the exported pack lacks a file the game needs at run time."""
    missing = audit_pack.missing(pack)
    if missing:
        raise SystemExit(f'{pack} lacks required files: ' + ', '.join(missing))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('platform', choices=['web', 'android'])
    parser.add_argument('--output', type=pathlib.Path, required=True)
    here = pathlib.Path(__file__).resolve().parents[1]
    default_project = here / 'game' if (here / 'game/project.godot').exists() else here
    parser.add_argument('--project', type=pathlib.Path, default=default_project)
    parser.add_argument('--godot', default=shutil.which('godot-4') or shutil.which('godot'))
    parser.add_argument('--sdk', default=os.environ.get('ANDROID_HOME') or os.environ.get('ANDROID_SDK_ROOT'))
    parser.add_argument('--java', default=os.environ.get('JAVA_HOME'))
    parser.add_argument('--release', action='store_true', help='Release export (Android: needs release signing credentials).')
    args = parser.parse_args()
    project, output = args.project.resolve(), args.output.resolve()
    if output.is_relative_to(project):
        parser.error('Keep builds outside the engine source folder.')
    if not args.godot:
        parser.error('Install Godot 4.8 and its export templates.')
    notices = notices_dir(project)
    if args.platform == 'web' and output.exists():
        shutil.rmtree(output)
    output.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    with tempfile.TemporaryDirectory(prefix='demiurges-export-') as temp:
        temp = pathlib.Path(temp)
        stage = temp / 'project'
        stage_project(project, stage)
        if args.platform == 'android':
            android_settings(temp, args.sdk, args.java, settings_name(args.godot), env)
            android_notices(stage, notices, args.godot, env)
        run_checked([args.godot, '--headless', '--path', stage, '--editor', '--import', '--quit'], env=env)
        credentials = project / '.godot/export_credentials.cfg'
        if args.release and credentials.exists():
            shutil.copyfile(credentials, stage / '.godot/export_credentials.cfg')
        name = 'index.html' if args.platform == 'web' else ('demiurges.apk' if args.release else 'demiurges-debug.apk')
        run_checked([args.godot, '--headless', '--path', stage, '--export-release' if args.release else '--export-debug',
                     'Web' if args.platform == 'web' else 'Android', output / name], env=env)
        if args.platform == 'web':
            finish_web(stage, output, notices, args.godot, env)
        else:
            missing = audit_pack.missing_in_apk(output / name)
            if missing:
                raise SystemExit(f'{output / name} lacks required files: ' + ', '.join(missing))
    print(output / name)


if __name__ == '__main__':
    main()
