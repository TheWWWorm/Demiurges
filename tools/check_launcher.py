#!/usr/bin/env python3
"""Exercise the launcher's real game protocol without touching player data."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--exported', action='store_true', help='The binary is an exported game, not an editor.')
    parser.add_argument('--render', action='store_true', help='Also render the Vulkan probe on this machine.')
    opts = parser.parse_args()
    binary = shutil.which(opts.godot) or str(Path(opts.godot).resolve())
    # GPU driver/antivirus handles can briefly outlive the rendered process on
    # Windows. They must not turn a successful protocol check into a failure.
    with tempfile.TemporaryDirectory(prefix='demiurges-launcher-protocol-', ignore_cleanup_errors=True) as temporary:
        scratch = Path(temporary)
        env = dict(os.environ, APPDATA=str(scratch / 'appdata'), XDG_DATA_HOME=str(scratch / 'data'))
        user = scratch / ('appdata/Godot/app_userdata/Etherlords Duel' if os.name == 'nt' else 'data/godot/app_userdata/Etherlords Duel')
        user.mkdir(parents=True)
        settings = user / 'settings.json'
        count = 0

        def request(action, choices=None, render=False, ok=True, owner=''):
            nonlocal count
            count += 1
            path = scratch / f'request-{count}.json'
            payload = {'protocol': 1, 'action': action}
            if choices is not None:
                payload['settings'] = choices
            path.write_text(json.dumps(payload), encoding='utf-8')
            args = [binary]
            if not opts.exported:
                args += ['--path', str(ROOT / 'game')]
            if render:
                args += ['--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan',
                         '--graphics-sdk=' + owner, '--audio-driver', 'Dummy', '--windowed', '--resolution', '256x144', '--position', '-32000,-32000']
            else:
                args += ['--headless', '--graphics-sdk=']
            args += ['--', ('--launcher-probe=' if render else '--launcher-settings=') + str(path)]
            result = subprocess.run(args, cwd=Path(binary).parent if opts.exported else ROOT, env=env,
                                    capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=75)
            log = result.stdout + result.stderr
            assert 'SCRIPT ERROR:' not in log and 'Parse Error:' not in log, log
            reply = json.loads(Path(str(path) + '.result.json').read_text(encoding='utf-8'))
            assert reply['protocol'] == 1 and reply['ok'] is ok, (reply, log)
            assert result.returncode == (0 if ok else 1), (result.returncode, log)
            return reply

        initial = request('read')
        assert initial['settings']['renderer'] == 0 and not settings.exists()
        fixture = {'version': 6, 'edition': 'el2', 'shared': {'ambience': 0.33, 'terrain_detail': True, 'renderer': 0},
                   'el1': {'music': 0.2, 'hotkeys': {'end_phase': 65}}, 'el2': {'music': 0.7}}
        settings.write_text(json.dumps(fixture), encoding='utf-8')
        before = settings.read_bytes()
        validated = request('validate', {'renderer': 1, 'upscaler': 2, 'frame_generation': True})
        assert settings.read_bytes() == before, 'Validation wrote settings.'
        # The graphics check runs with these arguments: every DLSS feature loads.
        assert not any(arg.startswith('--graphics-sdk-features=') for arg in validated['arguments'])
        applied = request('write', {'renderer': 1, 'upscaler': 2, 'upscale_quality': 2,
                                    'frame_generation': True, 'path_tracing': True, 'ray_reconstruction': True})
        assert applied['settings']['upscaler'] == 2 and '--graphics-sdk=nvidia' in applied['arguments']
        # Play loads only the DLSS features the settings use.
        assert '--graphics-sdk-features=dlss,rr,fg' in applied['arguments']
        saved = json.loads(settings.read_text())
        assert saved['shared']['ambience'] == 0.33 and saved['shared']['terrain_detail'] is True
        assert saved['el1']['music'] == 0.2 and saved['el2']['music'] == 0.7 and saved['el1']['hotkeys']['end_phase'] == 65
        assert saved['edition'] == 'el2'
        before = settings.read_bytes()
        for choices in ({'renderer': 8}, {'upscaler': 3}, {'path_tracing': 'yes'}, {'music': 0.5}, {'renderer': 0.5}):
            request('write', choices, ok=False)
            assert settings.read_bytes() == before, 'Invalid request changed settings.'
        marker = user / 'crash' / f'running_{os.getpid()}.cfg'
        marker.parent.mkdir(exist_ok=True)
        marker.write_text('[session]\n')
        request('write', {'renderer': 0}, ok=False)
        assert settings.read_bytes() == before, 'Settings changed while another game session was alive.'
        marker.unlink()
        compatible = request('write', {'renderer': 0})
        assert compatible['settings']['upscaler'] == 0 and not compatible['settings']['path_tracing'] and not compatible['settings']['ray_reconstruction']
        assert compatible['arguments'] == ['--rendering-method', 'gl_compatibility', '--graphics-sdk=']
        settings.write_text(json.dumps({'version': 5, 'shared': {'upscaling': 22, 'renderer': 1}, 'edition': 'el1'}))
        migrated = request('read')
        assert migrated['settings']['upscaler'] == 2 and migrated['settings']['upscale_quality'] == 2
        assert json.loads(settings.read_text())['version'] == 5, 'Reading migrated preferences wrote them.'
        for invalid in ('not JSON', json.dumps({'version': 999, 'shared': {}})):
            settings.write_text(invalid)
            request('write', {'renderer': 0}, ok=False)
            assert settings.read_text() == invalid
        settings.unlink()
        request('probe', {'renderer': 1}, ok=False)
        if opts.render:
            reply = request('probe', {'renderer': 1}, render=True)
            assert reply['supported'] and reply['drawn'], reply
            print('Vulkan probe:', reply['adapter'], reply['api'])
            assert not settings.exists(), 'Graphics probe wrote preferences.'
            if not initial['compiled']['nvidia']:
                unavailable = request('probe', {'renderer': 1, 'upscaler': 2}, render=True, owner='nvidia')
                assert unavailable['drawn'] and not unavailable['supported'] and unavailable['upscaling_reason']
        assert not list((user / 'crash').glob('running_*.cfg')), 'Helper processes created game session markers.'
        assert not (user / 'profiles.json').exists(), 'Helper processes changed content registration.'
        print(f'Launcher game protocol: {count} requests passed; player data was isolated.')


if __name__ == '__main__':
    main()
