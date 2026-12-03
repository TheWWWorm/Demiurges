// End-to-end first installation without publishing a test release. Only the
// QA copy's HTTP transport is replaced by a local mirror. Production signature,
// hash, extraction, activation, IPC, graphics probing and launch code all run.
const fs = require('node:fs/promises');
const path = require('node:path');
const { execFileSync, spawn } = require('node:child_process');
const assert = require('node:assert/strict');
const repo = path.resolve(__dirname, '../..');
async function main() {
  if (!process.argv[2]) throw Error('Usage: node launcher/electron/check-install.cjs RELEASE_DIRECTORY [--profiles PATH]');
  const release = path.resolve(process.argv[2]);
  const version = require('../package.json').version;
  const source = path.join(release, `Demiurges-Launcher-${version}-standalone-windows-x86_64`);
  const scratch = path.join(repo, 'build', 'launcher-first-install-' + Date.now());
  const target = path.join(scratch, 'standalone');
  await fs.cp(source, target, { recursive: true });
  const current = JSON.parse(await fs.readFile(path.join(target, 'current.json')));
  assert(!current.game, 'The starting package must contain only the launcher');
  const sourceDir = path.join(repo, 'launcher/windows');
  const common = await fs.readFile(path.join(sourceDir, 'Common.cs'), 'utf8');
  const factory = 'var client = new HttpClient { Timeout = TimeSpan.FromMinutes(30) };';
  assert.equal(common.split(factory).length, 2, 'The transport seam must match exactly once');
  const qaCommon = path.join(scratch, 'Common.LocalMirror.cs');
  await fs.writeFile(qaCommon, common.replace(factory, 'var client = new HttpClient(new LocalReleaseMirror()) { Timeout = TimeSpan.FromMinutes(30) };'));
  const mirror = path.join(scratch, 'LocalReleaseMirror.cs');
  await fs.writeFile(mirror, `
using System;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Threading;
using System.Threading.Tasks;
namespace Demiurges.Launcher {
  internal sealed class LocalReleaseMirror : HttpMessageHandler {
    protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token) {
      token.ThrowIfCancellationRequested();
      string name = Path.GetFileName(request.RequestUri.AbsolutePath);
      string folder = Environment.GetEnvironmentVariable("DEMIURGES_TEST_RELEASE");
      var response = new HttpResponseMessage(HttpStatusCode.OK) { RequestMessage = request,
        Content = new StreamContent(File.OpenRead(Path.Combine(folder, name))) };
      return Task.FromResult(response);
    }
  }
}`);
  const nativeHost = path.join(target, current.launcher.path, 'resources/LauncherHost.exe');
  const compiler = path.join(process.env.WINDIR, 'Microsoft.NET/Framework64/v4.0.30319/csc.exe');
  const references = ['System','System.Core','System.Drawing','System.Windows.Forms','System.Web.Extensions','System.Net.Http','System.IO.Compression','System.IO.Compression.FileSystem'].map(name => '/reference:' + name + '.dll');
  execFileSync(compiler, ['/nologo','/optimize+','/platform:x64','/warnaserror+','/target:exe','/out:' + nativeHost,
    '/win32manifest:' + path.join(sourceDir, 'app.manifest'), '/resource:' + path.join(sourceDir, 'update-public-key.xml') + ',Demiurges.UpdateKey.xml',
    ...references, qaCommon, mirror, ...['LauncherHost.cs','GameClient.cs','StartupSettings.cs','GraphicsAdapter.cs'].map(name => path.join(sourceDir, name))], { stdio: 'inherit', windowsHide: true });
  const code = await new Promise((resolve, reject) => {
    const child = spawn(process.execPath, [path.join(__dirname, 'check.cjs'), '--root', target, '--first-install', ...process.argv.slice(3)],
      { stdio: 'inherit', windowsHide: true, env: { ...process.env, DEMIURGES_TEST_RELEASE: release } });
    child.on('error', reject); child.on('exit', resolve);
  });
  assert.equal(code, 0, 'First-install integration checks failed');
  console.log('First-install evidence: ' + scratch);
}
main().catch(error => { console.error(error); process.exitCode = 1; });
