const path = require('node:path');
const fs = require('node:fs/promises');
const { packager } = require('@electron/packager');

async function build() {
  const project = path.resolve(__dirname, '..');
  const index = process.argv.indexOf('--output');
  const output = index >= 0 ? path.resolve(process.argv[index + 1]) : path.resolve(project, '../build/launcher');
  const staging = path.join(output, 'electron-source');
  await fs.mkdir(staging, { recursive: true });
  for (const name of ['main.cjs', 'preload.cjs', 'language.cjs', 'update-poller.cjs', 'ui']) {
    await fs.cp(path.join(__dirname, name), path.join(staging, 'electron', name), { recursive: true });
  }
  await fs.cp(path.join(project, 'assets'), path.join(staging, 'assets'), { recursive: true });
  await fs.copyFile(path.resolve(project, '../game/assets/branding/icon.ico'), path.join(staging, 'assets', 'icon.ico'));
  const metadata = require('../package.json');
  await fs.writeFile(path.join(staging, 'package.json'), JSON.stringify({ name: metadata.name, version: metadata.version, main: metadata.main, description: metadata.description, author: 'Demiurges contributors', license: 'Apache-2.0' }));
  for (const name of ['LICENSE.md', 'THIRD_PARTY_NOTICES.md']) await fs.copyFile(path.resolve(project, '..', name), path.join(staging, name));
  const result = await packager({
    dir: staging, out: path.join(output, 'electron'), name: 'Launcher', executableName: 'Launcher',
    platform: 'win32', arch: 'x64', electronVersion: metadata.devDependencies.electron,
    asar: true, overwrite: true, prune: false,
    icon: path.resolve(project, '../game/assets/branding/icon.ico'),
    extraResource: [path.join(output, 'LauncherHost.exe')],
    appVersion: metadata.version, appCopyright: 'Demiurges contributors',
    win32metadata: { CompanyName: 'Demiurges', FileDescription: 'Demiurges Launcher', ProductName: 'Demiurges Launcher' }
  });
  console.log('Packaged Electron launcher: ' + result.join(', '));
}
build().catch(error => { console.error(error); process.exitCode = 1; });
