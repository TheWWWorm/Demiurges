const { _electron: electron } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const repo = path.resolve(__dirname, '../..');
const evidence = path.join(repo, 'build/launcher-electron-check');
const uiOnly = process.argv.includes('--ui-only');
const rootIndex = process.argv.indexOf('--root');
const installRoot = rootIndex >= 0 ? path.resolve(process.argv[rootIndex + 1]) : null;
let checks = 0;
function check(value, message) { assert.ok(value, message); checks++; }
async function main() {
  const { updatePoller, UPDATE_INTERVAL } = require('./update-poller.cjs');
  let timedCheck, interval, requests = 0, delivered = 0;
  const poller = updatePoller(async () => { requests++; return { available: true }; }, () => delivered++, {
    setInterval(callback, ms) { timedCheck = callback; interval = ms; return 1; }, clearInterval() {}
  });
  await new Promise(resolve => setImmediate(resolve));
  check(requests === 1 && delivered === 1, 'Updates checked automatically on startup');
  check(interval === 3600000 && interval === UPDATE_INTERVAL, 'Automatic update interval is exactly one hour');
  timedCheck(); await new Promise(resolve => setImmediate(resolve));
  check(requests === 2, 'Hour timer rechecks updates'); poller.stop();
  const { chooseLanguage } = require('./language.cjs');
  check(chooseLanguage(null, ['ru-RU','en-US']) === 'ru', 'Russian Windows defaults to Russian');
  check(chooseLanguage(null, ['en-US','ru-RU']) === 'en' && chooseLanguage(null, ['pl-PL']) === 'en', 'Other display languages default to English');
  check(chooseLanguage('en', ['ru-RU']) === 'en' && chooseLanguage('ru', ['en-US']) === 'ru', 'Saved language overrides the system');
  await fs.mkdir(evidence, { recursive: true });
  let executablePath = require('electron'), args;
  if (uiOnly) {
    // Exercise the shipped HTML, CSS and preload in a real sandboxed Electron
    // window. Only the native service is replaced for deterministic UI states.
    const fixture = path.join(evidence, 'fixture.cjs');
    await fs.writeFile(fixture, `
      const {app,BrowserWindow,ipcMain}=require('electron');
      app.disableHardwareAcceleration();
      let config={renderer:1,upscaler:0,upscale_quality:1,path_tracing:false,frame_generation:false,ray_reconstruction:false};
      let pending, language='en', updater, installAttempts=0, gpuChoice='auto';
      global.fixtureCalls=[];
      const fresh=!!process.env.LAUNCHER_TEST_FRESH;
      let unset=process.env.LAUNCHER_TEST_COMPATIBILITY==='unset';
      if(process.env.LAUNCHER_TEST_COMPATIBILITY)config.renderer=0;
      const state={game:fresh?null:'0.35.0',launcher:'1.0.0',installed:!fresh,canRollback:!fresh,running:false};
      // The installed version published again with a greater build number.
      const rebuild=!!process.env.LAUNCHER_TEST_REBUILD; let rebuilt=false;
      const release=()=>rebuild?{available:!rebuilt,game:'0.35.0',launcher:'1.0.0',gameAvailable:!rebuilt,launcherAvailable:false}:{available:true,game:'0.36.0',launcher:'1.1.0',gameAvailable:true,launcherAvailable:true};
      app.whenReady().then(()=>{
        const w=new BrowserWindow({width:1120,height:800,frame:false,webPreferences:{preload:${JSON.stringify(path.join(__dirname, 'preload.cjs'))},sandbox:true,contextIsolation:true,nodeIntegration:false}});
        ipcMain.handle('launcher:run',async(e,action,settings)=>{
          global.fixtureCalls.push(action);
          if(action==='state')return state;
          if(action==='initialize')return {state,preferences:state.installed?{renderer_unset:unset,settings:config,compiled:{nvidia:true,amd:true},recovery:false}:null,capabilities:null,gpus:{selected:gpuChoice,automatic:'NVIDIA GeForce RTX 4090 Laptop GPU',adapters:[{id:'1002:15bf:AMD Radeon 780M Graphics',name:'AMD Radeon 780M Graphics',discrete:false,integrated:true},{id:'10de:2717:NVIDIA GeForce RTX 4090 Laptop GPU',name:'NVIDIA GeForce RTX 4090 Laptop GPU',discrete:true,integrated:false}]}};
          if(action==='gpu'){gpuChoice=settings;return {gpus:{selected:gpuChoice,automatic:'NVIDIA GeForce RTX 4090 Laptop GPU',adapters:[{id:'1002:15bf:AMD Radeon 780M Graphics',name:'AMD Radeon 780M Graphics',discrete:false,integrated:true},{id:'10de:2717:NVIDIA GeForce RTX 4090 Laptop GPU',name:'NVIDIA GeForce RTX 4090 Laptop GPU',discrete:true,integrated:false}]},capabilities:null};}
          if(action==='read')return {renderer_unset:fresh,settings:fresh?{...config,renderer:0}:config,compiled:{nvidia:true,amd:true},recovery:false};
          if(action==='save'){config=settings;unset=false;return {renderer_unset:unset,settings:config};}
          if(action==='probe')return new Promise((resolve,reject)=>{pending=()=>reject(Error('Operation cancelled.'));setTimeout(()=>{pending=null;resolve({supported:true,drawn:true,adapter:'NVIDIA GeForce RTX 3090 Ti',driver:'vulkan',api:'1.4',problems:[]});},500);});
          if(action==='check')return updater.refresh();
          if(action==='capabilities')return {adapter:'Fixture '+(process.env.LAUNCHER_TEST_GPU||'nvidia'),forward:true,path_tracing:true,vendors:{nvidia:{upscaling:!process.env.LAUNCHER_TEST_GPU,frame_generation:false,ray_reconstruction:!process.env.LAUNCHER_TEST_GPU,frame_generation_reason:'DLSS Frame Generation is not available: it needs a GeForce RTX 40 series or newer GPU, a current driver and Windows hardware-accelerated GPU scheduling.'},amd:{upscaling:true,frame_generation:process.env.LAUNCHER_TEST_GPU!=='intel',ray_reconstruction:false}}};
          if(action==='install')return new Promise((resolve,reject)=>{installAttempts++;setTimeout(()=>w.webContents.send('launcher:event',{type:'update-progress',data:45}),350);setTimeout(()=>{if(fresh&&installAttempts===1){reject(Error('The downloaded package failed its checksum. The installed version was kept.'));return;}state.game=release().game;rebuilt=true;state.installed=true;resolve({state,restart:false});},2000);});
          throw Error('Fixture action not implemented: '+action);
        });
        ipcMain.handle('launcher:cancel',()=>pending?.());
        ipcMain.handle('launcher:language',(_,value)=>{if(value)language=value;return language;});
        ipcMain.handle('launcher:window',(_,command)=>{if(command==='close')w.close();});
        w.webContents.once('did-finish-load',()=>{updater=require(${JSON.stringify(path.join(__dirname, 'update-poller.cjs'))}).updatePoller(async()=>release(),data=>w.webContents.send('launcher:event',{type:'update-check',data}));});
        app.on('before-quit',()=>updater?.stop());
        w.loadFile(${JSON.stringify(path.join(__dirname, 'ui/index.html'))});
      });app.on('window-all-closed',()=>app.quit());
    `);
    args = [fixture];
  } else {
    if (!installRoot) throw Error('Pass --ui-only or --root INSTALLATION.');
    const current = JSON.parse(await fs.readFile(path.join(installRoot, 'current.json')));
    executablePath = path.join(installRoot, current.launcher.path, 'Launcher.exe');
    args = ['--root', installRoot, '--no-minimize'];
  }
  const appData = path.join(evidence, uiOnly ? 'fixture-userdata' : 'game-userdata-' + Date.now());
  await fs.mkdir(appData, { recursive: true });
  if (!uiOnly) {
    const electronProfile = path.join(appData, 'launcher');
    await fs.mkdir(electronProfile, { recursive: true });
    args.push('--user-data-dir', electronProfile);
  }
  const profilesIndex = process.argv.indexOf('--profiles');
  if (!uiOnly && profilesIndex >= 0) {
    const user = path.join(appData, 'Godot/app_userdata/Etherlords Duel');
    await fs.mkdir(user, { recursive: true });
    await fs.copyFile(path.resolve(process.argv[profilesIndex + 1]), path.join(user, 'profiles.json'));
    await fs.writeFile(path.join(user, 'settings.json'), JSON.stringify({version:6,edition:'el1',shared:{},el1:{movies:0},el2:{movies:0}}));
  }
  const env = { ...process.env, APPDATA: appData }; delete env.ELECTRON_RUN_AS_NODE;
  const openedAt = Date.now();
  const app = await electron.launch({ executablePath, args, env, timeout: 30000 });
  const errors = [];
  let ownedGame = null;
  try {
    const page = await app.firstWindow(); page.on('pageerror', error => errors.push(error.message));
    await page.locator('#play').waitFor({ state: 'visible' });
    await page.waitForFunction(() => !document.getElementById('play').disabled, null, { timeout: 60000 });
    if (process.argv.includes('--first-install')) {
      await page.locator('#language-en').click();
      check(await page.locator('#play-label').textContent() === 'Install Demiurges', 'Packaged standalone launcher starts without game files');
      check(!JSON.parse(await fs.readFile(path.join(installRoot, 'current.json'))).game, 'Standalone state has no fabricated installed game');
      await page.screenshot({ scale: 'css', path: path.join(evidence, 'standalone-before-install.png') });
      await page.locator('#play').click();
      await page.waitForFunction(() => document.getElementById('play-label').textContent === 'Play' && !document.getElementById('play').disabled, null, { timeout: 180000 });
      const state = JSON.parse(await fs.readFile(path.join(installRoot, 'current.json')));
      check(state.game && !state.previous_game, 'First signed installation activates the real game without a rollback target');
      check((await fs.stat(path.join(installRoot, state.game.path, 'Demiurges.pck'))).size > 1024, 'First installation extracts the actual exported game');
      console.log('First installation completed: ' + state.game.version);
    }
    if (!uiOnly) console.log('Launcher ready: ' + (Date.now() - openedAt) + ' ms from application start.');
    await page.waitForFunction(() => [...document.images].every(img => img.complete && img.naturalWidth > 0));
    await page.locator('#language-en').click();
    check(await page.locator('#graphics-state').isVisible(), 'Automatic graphics status is visible below Play');
    await page.screenshot({ scale: 'css', path: path.join(evidence, uiOnly ? 'ui-startup.png' : 'app-startup.png') });
    check(await page.evaluate(() => typeof require === 'undefined' && typeof process === 'undefined'), 'Renderer has no Node access');
    for (const [width, height] of [[1120,800],[900,650],[700,560],[1600,900]]) {
      await app.evaluate(({ BrowserWindow }, size) => BrowserWindow.getAllWindows()[0].setContentSize(...size), [width,height]);
      await page.waitForFunction(size => Math.abs(innerWidth - size[0]) <= 2 && Math.abs(innerHeight - size[1]) <= 2, [width,height]);
      const layout = await page.evaluate(() => {
        const visible = id => { const r = document.getElementById(id).getBoundingClientRect(); return r.left >= 0 && r.right <= innerWidth && r.top >= 0 && r.bottom <= innerHeight; };
        return { width: document.documentElement.scrollWidth <= innerWidth, height: document.documentElement.scrollHeight <= innerHeight,
          actions: ['play','tab-graphics','tab-updates','probe','save','safe','logs','language-en','language-ru'].every(visible), fieldText: document.querySelector('#renderer').selectedOptions[0].textContent,
          footerClear: document.querySelector('.panels').getBoundingClientRect().bottom <= document.querySelector('footer').getBoundingClientRect().top };
      });
      check(layout.width && layout.height && layout.actions && layout.footerClear, `No clipped navigation/actions at ${width}×${height}`);
      check(layout.fieldText.length > 10, 'Selected renderer has a visible label');
      await page.screenshot({ scale: 'css', path: path.join(evidence, `${uiOnly ? 'ui' : 'app'}-${width}x${height}.png`) });
      await page.locator('#language-ru').click();
      await page.waitForFunction(() => document.documentElement.lang === 'ru');
      check((await page.locator('#play-label').textContent()) === 'Играть' && (await page.locator('#tab-graphics').textContent()) === 'Графика', 'Russian controls update without restart');
      const fits = await page.locator('#safe').evaluate(el => el.scrollWidth <= el.clientWidth && el.getBoundingClientRect().right <= innerWidth);
      check(fits, `Russian recovery control fits at ${width}×${height}`);
      await page.screenshot({ scale: 'css', path: path.join(evidence, `${uiOnly ? 'ui' : 'app'}-ru-${width}x${height}.png`) });
      await page.locator('#language-en').click();
    }
    await app.evaluate(({ BrowserWindow }) => BrowserWindow.getAllWindows()[0].setSize(1120,800));
    if (uiOnly) {
      check(await page.locator('#gpu-field').isVisible() && await page.locator('#gpu option').count() === 3, 'Hybrid systems offer automatic choice and both GPUs');
      check((await page.locator('#gpu').inputValue()) === 'auto' && (await page.locator('#gpu option').first().textContent()).includes('RTX 4090'), 'Automatic choice names the preferred discrete GPU');
      await page.waitForFunction(() => !document.getElementById('gpu').disabled);
      const before = await app.evaluate(() => global.fixtureCalls.filter(action => action === 'capabilities').length);
      await page.locator('#gpu').selectOption('1002:15bf:AMD Radeon 780M Graphics');
      await page.waitForFunction(() => !document.getElementById('gpu').disabled && document.getElementById('gpu').value.startsWith('1002:'));
      await page.waitForFunction(() => !document.getElementById('upscaler').disabled);
      check(await app.evaluate(() => global.fixtureCalls.includes('gpu')), 'Choosing a GPU is saved by the native host');
      check(await app.evaluate(() => global.fixtureCalls.filter(action => action === 'capabilities').length) > before, 'Choosing a GPU rechecks graphics for that GPU');
      await page.locator('#language-ru').click();
      check((await page.locator('#gpu option').first().textContent()).startsWith('Автоматически') && (await page.locator('label[for=gpu]').textContent()) === 'Видеокарта', 'GPU choice is translated');
      await page.screenshot({ scale: 'css', path: path.join(evidence, 'ui-gpu-ru.png') });
      await page.locator('#language-en').click();
      await page.locator('#gpu').selectOption('auto');
      await page.waitForFunction(() => !document.getElementById('gpu').disabled && document.getElementById('gpu').value === 'auto');
    }
    await page.locator('#renderer').selectOption('0');
    check(await page.locator('#path_tracing').isDisabled() && await page.locator('#upscaler').isDisabled(), 'Compatibility disables Vulkan-only features');
    await page.locator('#renderer').selectOption('1');
    // A cold GPU/driver cache probes each SDK in a separate actual game process.
    // Play stays available during this first detection, but feature editing waits.
    await page.waitForFunction(() => !document.getElementById('upscaler').disabled, null, { timeout: 180000 });
    check((await page.locator('#graphics-message').textContent()).includes('Graphics ready'), 'New systems are checked automatically before any manual Recheck click');
    await page.locator('#upscaler').selectOption('2');
    // The fixture GPU lacks DLSS Frame Generation; real GPUs follow their probe.
    let dlssFrames = false;
    // Ray Reconstruction follows the probe as well; the fixture GPU offers it.
    let dlssRays = true;
    if (!uiOnly) {
      const file = JSON.parse(await fs.readFile(path.join(appData, 'Godot/app_userdata/Etherlords Duel/launcher-capabilities.json')));
      const nvidia = (file.entries || [file]).find(entry => entry.complete)?.capabilities?.vendors?.nvidia;
      dlssFrames = !!nvidia?.frame_generation;
      dlssRays = !!nvidia?.ray_reconstruction;
    }
    check((await page.locator('#frame_generation').isDisabled()) === !dlssFrames, 'NVIDIA frame generation follows the probed hardware support');
    await page.locator('#upscale_quality').selectOption('2');
    await page.locator('#path_tracing').check();
    check((await page.locator('#ray_reconstruction').isEnabled()) === dlssRays, 'DLSS plus path tracing permits ray reconstruction where the probe offers it');
    if (dlssRays) await page.locator('#ray_reconstruction').check();
    await page.locator('#upscaler').selectOption('0');
    check(!await page.locator('#ray_reconstruction').isChecked() && await page.locator('#ray_reconstruction').isDisabled(), 'Removing DLSS clears dependent ray reconstruction');
    if (uiOnly) check(await page.locator('#frame_generation').isEnabled(), 'AMD frame generation remains available without upscaling');
    await page.locator('#path_tracing').uncheck();
    await page.locator('#probe').click();
    await page.waitForFunction(() => document.getElementById('status').textContent.includes('Graphics test passed'), null, { timeout: 60000 });
    check(await page.locator('#capabilities').isVisible(), 'Real graphics results are readable');
    await page.locator('#save').click();
    await page.waitForFunction(() => document.getElementById('status').textContent.includes('settings saved'), null, { timeout: 60000 });
    check(await page.locator('#save').isDisabled(), 'Saved state clears unsaved changes');
    if (uiOnly) {
      await page.locator('#probe').click(); await page.locator('#cancel').click();
      await page.waitForFunction(() => document.getElementById('status').textContent.includes('cancelled'));
      check(await page.locator('#play').isEnabled(), 'Cancelled test restores controls');
      await page.locator('#tab-updates').click(); await page.locator('#check').click();
      await page.locator('#install').waitFor({ state: 'visible' });
      check(await page.locator('#update-dot').isVisible(), 'Available update is actionable');
      await page.locator('#language-ru').click();
      check((await page.locator('#update-title').textContent()) === 'Доступна новая версия', 'Dynamic update state switches language');
      await page.locator('#language-en').click();
      await page.screenshot({ scale: 'css', path: path.join(evidence, 'ui-updates.png') });
      await page.locator('#tab-updates').press('ArrowLeft');
      check(await page.locator('#graphics').isVisible(), 'Tabs support keyboard navigation');
      check(await page.locator('#quick-update').isVisible() && (await page.locator('#download-version').textContent()) === '0.36.0', 'Automatic update appears beside Play');
      check(await page.locator('#update-dot').evaluate(el => getComputedStyle(el).animationName === 'update-pulse'), 'Update dot pulses');
      await page.screenshot({ scale:'css', path:path.join(evidence,'ui-update-ready.png') });
      await page.locator('#quick-update').click();
      await page.waitForFunction(()=>document.getElementById('download-version').textContent==='45%');
      check(await page.locator('#quick-update').evaluate(el=>el.classList.contains('loading')), 'Download button becomes a spinner with percentage');
      check(await page.evaluate(()=>[...document.querySelectorAll('button,select,input')].filter(el=>el.getClientRects().length).every(el=>el.disabled)), 'All other interface controls lock during installation');
      await page.screenshot({ scale:'css', path:path.join(evidence,'ui-update-progress.png') });
      await page.waitForFunction(()=>!document.getElementById('play').disabled);
      check(!await page.locator('#quick-update').isVisible(), 'Successful update removes the download button');
    } else {
      await page.evaluate(() => window.launcher.onEvent(event => { if (event.type === 'launch-route') window.launchRoute = event.data; if (event.type === 'game-started') {window.launchedPid = event.data.pid;window.launchMs=performance.now()-window.launchTime;} if (event.type === 'game-window') window.windowMs=performance.now()-window.launchTime; if (event.type === 'game-ready') window.readyMs=performance.now()-window.launchTime; }));
      for (const id of ['play', 'dirty', 'safe']) {
        if (id === 'dirty') { await page.locator('#upscaler').selectOption('2'); await page.locator('#upscale_quality').selectOption('1'); }
        const logs = path.join(appData, 'Godot/app_userdata/Etherlords Duel/logs/launcher');
        const beforeLogs = (await fs.readdir(logs)).sort();
        await page.evaluate(() => {window.launchedPid=null;window.launchRoute=null;window.windowMs=null;window.readyMs=null;window.launchTime=performance.now();}); await page.locator('#' + (id === 'dirty' ? 'play' : id)).click();
        await page.waitForFunction(() => window.launchedPid, null, { timeout: 60000 });
        ownedGame = await page.evaluate(() => window.launchedPid);
        const timing = await page.evaluate(()=>({milliseconds:window.launchMs,route:window.launchRoute}));
        console.log('Launch timing: '+id+' '+JSON.stringify(timing));
        if(id==='play') check(timing.route==='cached', 'Unchanged settings start the game without a helper or graphics probe');
        if(id==='dirty') check(timing.route==='native-settings', 'Unsaved preferences are applied without a game helper');
        // Verify the exact child belongs to this installation before closing it.
        const command = execFileSync('powershell.exe', ['-NoProfile','-Command', `$p=Get-CimInstance Win32_Process -Filter 'ProcessId = ${ownedGame}'; $p | Select-Object ExecutablePath,CommandLine | ConvertTo-Json -Compress`], { encoding:'utf8' });
        const processInfo = JSON.parse(command);
        check(path.resolve(processInfo.ExecutablePath).toLowerCase().startsWith(installRoot.toLowerCase() + path.sep), 'Launched child belongs to tested installation');
        check(processInfo.CommandLine.includes('--launcher-start') && processInfo.CommandLine.includes(id === 'safe' ? 'gl_compatibility' : 'forward_plus'), 'Launch preserves explicit renderer');
        if (id !== 'safe') {
          const cacheFile = JSON.parse(await fs.readFile(path.join(appData, 'Godot/app_userdata/Etherlords Duel/launcher-capabilities.json')));
          const cached = cacheFile.entries ? cacheFile.entries.find(entry => entry.complete) : cacheFile;
          check(new RegExp('--gpu-index"?\\s+"?' + cached.capabilities.gpu_index + '(?:"|\\s|$)').test(processInfo.CommandLine), 'Play uses the same discrete GPU as the capability probe');
          check(JSON.stringify((await fs.readdir(logs)).sort()) === JSON.stringify(beforeLogs), 'Play creates no additional settings helper or graphics probe');
        }
        await page.waitForFunction(() => window.readyMs, null, { timeout: 60000 });
        console.log('Visible game timing: '+id+' '+JSON.stringify(await page.evaluate(()=>({windowMs:window.windowMs,readyMs:window.readyMs}))));
        // Wait for a real game window. If automatic renderer relaunch regresses,
        // the monitored child exits and this fails instead of overlooking it.
        execFileSync('powershell.exe', ['-NoProfile','-Command', `$p=Get-Process -Id ${ownedGame}; for($i=0;$i -lt 100 -and $p.MainWindowHandle -eq 0;$i++){Start-Sleep -Milliseconds 100;$p.Refresh()}; if($p.HasExited -or $p.MainWindowHandle -eq 0){throw 'Game window did not open'}; Start-Sleep -Seconds 2; $p.Refresh(); if($p.HasExited){throw 'Game relaunched unexpectedly'}; $null=$p.CloseMainWindow()`], { timeout:30000 });
        await page.waitForFunction(() => !document.getElementById('play').disabled, null, { timeout: 60000 }); ownedGame = null;
        check((await page.locator('#status').textContent()).includes('Game closed.'), `${id} starts and exits cleanly`);
      }
      await page.evaluate(() => document.querySelector('.panels').scrollTop = 0);
      await page.screenshot({ scale: 'css', path: path.join(evidence, 'app-final.png') });
      await page.locator('#language-ru').click();
    }
    check(errors.length === 0, 'No renderer JavaScript errors: ' + errors.join('; '));
  } finally {
    if (ownedGame) { try { process.kill(ownedGame); } catch {} }
    await app.close();
  }
  if (!uiOnly) {
    const logs = path.join(appData, 'Godot/app_userdata/Etherlords Duel/logs/launcher');
    const priorLogs = (await fs.readdir(logs)).length;
    const warmOpenedAt = Date.now();
    const restarted = await electron.launch({ executablePath, args, env, timeout: 30000 });
    try {
      const page = await restarted.firstWindow();
      await page.waitForFunction(() => !document.getElementById('play').disabled, null, { timeout: 60000 });
      check(await page.locator('html').getAttribute('lang') === 'ru', 'Language survives a complete launcher restart');
      check((await page.locator('#play-label').textContent()) === 'Играть', 'Saved Russian preference is applied before playing');
      await page.waitForFunction(() => !document.getElementById('upscaler').disabled, null, { timeout: 180000 });
      console.log('Cached launcher ready: ' + (Date.now() - warmOpenedAt) + ' ms.');
      check((await fs.readdir(logs)).length === priorLogs, 'Restart reads settings and cached capabilities without any game helper');
      await page.screenshot({ scale: 'css', path: path.join(evidence, 'app-final-ru.png') });
    } finally { await restarted.close(); }
  }
  if (uiOnly) for(const gpu of ['amd','intel']) {
    const simulated = await electron.launch({executablePath,args,env:{...env,LAUNCHER_TEST_GPU:gpu},timeout:30000});
    try {
      const page=await simulated.firstWindow();
      await page.waitForFunction(()=>!document.getElementById('path_tracing').disabled);
      check(await page.locator('#upscaler option[value="2"]').evaluate(el=>el.hidden), gpu+': NVIDIA DLSS is hidden');
      check(await page.locator('#ray_reconstruction').evaluate(el=>el.closest('label').hidden), gpu+': NVIDIA-only Ray Reconstruction is hidden');
      await page.locator('#upscaler').selectOption('1');
      check(await page.locator('#upscale_quality').isEnabled(), gpu+': supported FSR controls are available');
      check((await page.locator('#frame_generation').isEnabled())===(gpu==='amd'), gpu+': frame generation follows reported hardware support');
      await page.screenshot({scale:'css',path:path.join(evidence,'ui-'+gpu+'.png')});
    } finally {await simulated.close();}
  }
  // Compatibility nobody chose, or saved by an older version, becomes Vulkan once.
  if (uiOnly) for (const [saved, picked] of [['unset', '1'], ['chosen', '0']]) {
    const installed = await electron.launch({ executablePath, args, env: { ...env, LAUNCHER_TEST_COMPATIBILITY: saved }, timeout: 30000 });
    try {
      const page = await installed.firstWindow();
      await page.waitForFunction(() => !document.getElementById('play').disabled && document.getElementById('graphics-message').textContent.includes('Graphics ready'));
      check(await page.inputValue('#renderer') === picked, 'Installed game with ' + saved + ' Compatibility starts with renderer ' + picked);
      check(await page.locator('#save').isEnabled() === (saved === 'unset'), 'Only the automatic selection waits to be saved: ' + saved);
      if (saved === 'chosen') continue;
      await page.locator('#renderer').selectOption('0');
      await page.locator('#save').click();
      await page.waitForFunction(() => document.getElementById('status').textContent.includes('saved'));
      check(await page.inputValue('#renderer') === '0' && !await page.locator('#save').isEnabled(), 'Compatibility chosen after the automatic selection is kept');
    } finally { await installed.close(); }
  }
  if (uiOnly) {
    const rebuild = await electron.launch({ executablePath, args, env: { ...env, LAUNCHER_TEST_REBUILD: '1' }, timeout: 30000 });
    try {
      const page = await rebuild.firstWindow();
      await page.locator('#quick-update').waitFor({ state: 'visible' });
      await page.waitForFunction(() => !document.getElementById('quick-update').disabled);
      check(await page.locator('#game-version').textContent() === '0.35.0' && await page.locator('#download-version').textContent() === '0.35.0' && await page.locator('#update-dot').isVisible(), 'A new build of the installed version is offered beside Play');
      await page.locator('#tab-updates').click();
      check(await page.locator('#install').isVisible() && await page.locator('#update-title').textContent() === 'A new release awaits', 'A new build of the installed version can be installed from Updates');
      await page.screenshot({ scale: 'css', path: path.join(evidence, 'ui-same-version-update.png') });
      await page.locator('#quick-update').click();
      await page.waitForFunction(() => document.getElementById('status').textContent === 'Update installed.' && !document.getElementById('play').disabled);
      await page.locator('#check').click();
      await page.waitForFunction(() => document.getElementById('update-title').textContent === 'You’re up to date');
      check(!await page.locator('#quick-update').isVisible() && !await page.locator('#install').isVisible(), 'The installed build is not offered again');
    } finally { await rebuild.close(); }
    const fresh = await electron.launch({ executablePath, args, env: { ...env, LAUNCHER_TEST_FRESH: '1' }, timeout: 30000 });
    try {
      const page = await fresh.firstWindow();
      await page.waitForFunction(() => !document.getElementById('play').disabled);
      await page.locator('#update-dot').waitFor({ state: 'visible' });
      check(await page.locator('#play-label').textContent() === 'Install Demiurges', 'Standalone launcher offers first installation immediately');
      check(await page.locator('#first-install').isVisible() && !await page.locator('#graphics-settings').isVisible() && !await page.locator('#safe').isVisible(), 'Missing game gets a welcome screen without unusable graphics controls');
      check(!await page.locator('#quick-update').isVisible(), 'First installation uses one full-width primary action');
      check(await fresh.evaluate(() => !global.fixtureCalls.some(action => ['read','probe','capabilities'].includes(action))), 'No game helpers or GPU checks run before installation');
      for (const language of ['en','ru']) {
        await page.locator('#language-' + language).click();
        check(await page.locator('#play-label').textContent() === (language === 'en' ? 'Install Demiurges' : 'Установить Demiurges'), 'First-install button translates to ' + language);
        for (const size of [[1120,800],[700,560]]) {
          await fresh.evaluate(({ BrowserWindow }, size) => BrowserWindow.getAllWindows()[0].setContentSize(...size), size);
          await page.waitForFunction(size => Math.abs(innerWidth - size[0]) <= 2 && Math.abs(innerHeight - size[1]) <= 2, size);
          check(await page.locator('#play').evaluate(el => el.scrollWidth <= el.clientWidth && el.getBoundingClientRect().bottom < innerHeight) && await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), 'First-install layout fits ' + language + ' ' + size.join('×'));
          await page.screenshot({ scale: 'css', path: path.join(evidence, 'first-install-' + language + '-' + size.join('x') + '.png') });
        }
      }
      await page.locator('#language-en').click();
      await page.locator('#play').click();
      await page.waitForFunction(() => document.getElementById('play-label').textContent.includes('45%'));
      check(await page.locator('#play').evaluate(el => el.classList.contains('loading')) && await page.evaluate(() => [...document.querySelectorAll('button,select,input')].filter(el=>el.getClientRects().length).every(el=>el.disabled)), 'First installation shows progress and locks the interface');
      await page.screenshot({ scale: 'css', path: path.join(evidence, 'first-install-progress.png') });
      await page.waitForFunction(() => !document.getElementById('play').disabled);
      check(await page.locator('#play-label').textContent() === 'Install Demiurges' && (await page.locator('#status').textContent()).includes('checksum'), 'Failed first download keeps Install available for retry');
      check(await fresh.evaluate(() => !global.fixtureCalls.includes('capabilities')), 'Failed installation never starts graphics detection');
      await page.locator('#play').click();
      await page.waitForFunction(() => document.getElementById('graphics-message').textContent.includes('Graphics ready'));
      check(await page.locator('#play-label').textContent() === 'Play' && await page.locator('#play').isEnabled(), 'Successful first installation switches to Play');
      check(await page.inputValue('#renderer') === '1', 'A successful first check selects Vulkan over the fallback default');
      check(await fresh.evaluate(() => global.fixtureCalls.filter(action=>action==='capabilities').length === 1), 'Successful first installation checks graphics automatically once');
      check(await page.locator('#graphics-settings').isVisible() && !await page.locator('#first-install').isVisible(), 'Installed game reveals graphics settings');
    } finally { await fresh.close(); }
  }
  console.log(`Electron checks: ${checks} passed. Screenshots: ${evidence}`);
}
main().catch(error => { console.error(error); process.exitCode = 1; });
