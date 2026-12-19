'use strict';
const $ = id => document.getElementById(id);
const text = window.i18n.text;
const fields = ['renderer', 'upscaler', 'upscale_quality', 'path_tracing', 'frame_generation', 'ray_reconstruction'];
let autoRenderer = false, savedAuto = false, firstInstallCheck = false;
let loaded = false, busy = true, playing = false, starting = false, dirty = false, saved = '', installed = null, compiled = {}, lastProbe = null;
let hardware = null, hardwarePending = false, hardwareError = '', update = null, installing = false, checking = false, restartRequired = false;
let installPercent = 0, gpus = null, recheck = false;
const choices = () => Object.fromEntries(fields.map(key => [key, $(key).type === 'checkbox' ? $(key).checked : Number($(key).value)]));
function status(message, kind = '') { text('status', message); $('status-light').className = 'status-light ' + kind; }
function graphicsState(message, kind = '', parameters = {}) { text('graphics-message', message, parameters); $('graphics-state').className = 'graphics-state ' + kind; }
function updateControls() {
  const c = choices(), locked = busy || !loaded || installed?.running;
  const missing = installed && !installed.installed;
  const vendor = hardware?.vendors?.[c.upscaler === 2 ? 'nvidia' : 'amd'];
  for (const id of fields) $(id).disabled = locked;
  $('gpu').disabled = locked;
  $('upscaler').disabled = locked || c.renderer === 0 || !hardware;
  $('upscale_quality').disabled = locked || c.renderer === 0 || c.upscaler === 0;
  $('path_tracing').disabled = locked || c.renderer === 0 || !hardware?.path_tracing;
  $('frame_generation').disabled = locked || c.renderer === 0 || !vendor?.frame_generation;
  $('ray_reconstruction').disabled = locked || c.renderer === 0 || c.upscaler !== 2 || !c.path_tracing || !vendor?.ray_reconstruction;
  $('ray_reconstruction').closest('label').hidden = !hardware?.vendors?.nvidia?.ray_reconstruction;
  for (const option of $('upscaler').options) {
    const name = option.value === '1' ? 'amd' : option.value === '2' ? 'nvidia' : '';
    option.hidden = !!name && !hardware?.vendors?.[name]?.upscaling;
    option.disabled = option.hidden;
  }
  $('probe').disabled = locked || c.renderer === 0;
  $('save').disabled = locked || !dirty;
  $('play').disabled = missing ? busy || installed.running : locked || !installed?.installed || (autoRenderer && hardwarePending);
  $('play').classList.toggle('loading', missing && installing);
  $('play-icon').textContent = missing ? '⇩' : '▷';
  $('safe').disabled = busy || !installed?.installed || installed?.running;
  $('check').disabled = installing || checking;
  $('install').disabled = busy || installed?.running;
  $('rollback').disabled = busy || !installed?.canRollback || installed?.running;
  $('restart').disabled = busy;
  $('cancel').hidden = !busy || playing || installing;
  $('quick-update').hidden = missing || (!update?.available && !restartRequired && !installing);
  $('quick-update').disabled = busy || installed?.running;
  $('quick-update').classList.toggle('loading', installing);
  for (const button of document.querySelectorAll('.tabs button,.language-switch button,.window-controls button,#logs')) button.disabled = installing;
  text('play-label', missing ? (installing ? 'Installing… {percent}%' : 'Install Demiurges') : starting ? 'Starting…' : playing ? 'Game is running' : 'Play', { percent: installPercent });
  $('first-install').hidden = !missing;
  $('graphics-settings').hidden = !!missing;
  $('graphics-actions').hidden = !!missing || $('tab-graphics').getAttribute('aria-selected') !== 'true';
  $('safe').hidden = !!missing;
  document.querySelector('.rollback').hidden = !!missing;
  text('saved-state', dirty ? 'Unsaved changes' : '');
  const pending = hardwareError ? 'Graphics detection failed. Use Test graphics to retry.' : 'Checking graphics capabilities…';
  text('pt-help', c.renderer === 0 ? 'Requires Forward+ · Vulkan' : !hardware ? pending : !hardware.path_tracing ? 'Hardware path tracing is unavailable.' : 'Natural light and reflections');
  text('fg-help', c.renderer === 0 ? 'Requires Forward+ · Vulkan' : !hardware ? pending : !vendor?.frame_generation ? (vendor?.frame_generation_reason || 'Frame generation is unavailable on this configuration.') : c.upscaler === 0 ? 'AMD FSR · works at native resolution' : 'Smoother motion with supported hardware');
  text('rr-help', !c.path_tracing || c.upscaler !== 2 ? 'Requires DLSS and path-traced lighting' : !hardware ? 'Checking graphics capabilities…' : vendor?.ray_reconstruction ? 'Reconstructs path-traced light with DLSS' : (vendor?.ray_reconstruction_reason || 'Ray reconstruction is unavailable on this configuration.'));
  $('frame_generation').closest('label').title = window.i18n.t(vendor?.frame_generation_reason || '');
}
function applySettings(value, response = {}) {
  savedAuto = autoRenderer = response.renderer_unset === true && !response.recovery;
  for (const key of fields) { if ($(key).type === 'checkbox') $(key).checked = value[key]; else $(key).value = String(value[key]); }
  saved = JSON.stringify(choices()); dirty = false;
}
function showState(value) {
  installed = value;
  text('versions', value.installed ? 'Game {game}  ·  Launcher {launcher}' : 'Launcher {launcher}  ·  Game not installed', value);
  text('game-version', value.installed ? value.game : 'Not installed'); $('launcher-version').textContent = value.launcher;
}
// Adapter identities come from the native host; the list is fixed while the launcher runs.
function showGpus(value) {
  if (!value) return;
  const select = $('gpu');
  if (!gpus) {
    const add = (id, source, parameters) => {
      const option = document.createElement('option'); option.value = id; option.id = 'gpu-option-' + select.options.length;
      select.append(option); text(option.id, source, parameters);
    };
    add('auto', 'Automatic · {name}', { name: value.automatic || 'Graphics adapter' });
    for (const adapter of value.adapters) add(adapter.id, '{name} · {kind}', { name: adapter.name, kind: adapter.discrete ? 'Discrete GPU' : adapter.integrated ? 'Integrated GPU' : 'Graphics adapter' });
    $('gpu-field').hidden = value.adapters.length < 2;
  }
  gpus = value; select.value = value.selected;
}
function showProbe(result) {
  lastProbe = result;
  $('capabilities').hidden = false;
  text('adapter', result.adapter || 'Graphics adapter');
  text('api', '{driver} {api} · {result}', { driver: result.driver === 'vulkan' ? 'Vulkan' : result.driver, api: result.api, result: result.drawn ? 'Test scene rendered' : 'Rendering failed' });
  text('capability-detail', result.supported ? 'Your selected configuration passed. Performance depends on your graphics settings and scene.' : (result.problems || []).join('\n'));
  status(result.supported ? 'Graphics test passed. Ready to play.' : 'Some selected features are unavailable. See the graphics check.', result.supported ? 'success' : 'error');
}
async function operation(action, message, done, payload = choices()) {
  if (busy) return;
  busy = true; $('cancel').disabled = false; status(message, 'busy'); updateControls();
  try { const result = await window.launcher.run(action, payload); await done?.(result); }
  catch (error) { status(error.message.replace(/^Error invoking remote method '[^']+': (Error: )?/, ''), 'error'); }
  finally { busy = false; playing = false; starting = false; updateControls(); if (!hardware) detectHardware(); }
}
function applyHardware(result) {
      hardware = result;
      graphicsState(result.forward ? 'Graphics ready · {adapter}' : 'Use Compatibility mode on this system.', result.forward ? '' : 'failed', { adapter: result.adapter || '' });
      $('graphics-state').title = window.i18n.t(result.cached ? 'Saved graphics check reused. Rechecking is optional.' : 'Graphics checked automatically. Results saved for next time.');
      const fsr = $('upscaler').querySelector('option[value="1"]');
      fsr.textContent = hardware.vendors?.amd?.upscaler_name || 'AMD FSR';
      if (!lastProbe) {
        $('capabilities').hidden = false;
        text('adapter', hardware.adapter || 'Graphics adapter');
        text('api', 'Vulkan {api} · {kind}', { api: hardware.api, kind: hardware.discrete ? 'Discrete GPU' : 'Graphics adapter' });
        text('capability-detail', result.cached ? 'Saved graphics check reused. Rechecking is optional.' : 'Graphics checked automatically. Results saved for next time.');
      }
      if (autoRenderer) $('renderer').value = result.forward ? '1' : '0';
      const current = choices();
      const vendor = hardware.vendors?.[current.upscaler === 2 ? 'nvidia' : 'amd'];
      if (current.upscaler !== 0 && !vendor?.upscaling) $('upscaler').value = '0';
      if (!hardware.path_tracing) $('path_tracing').checked = false;
      const selected = hardware.vendors?.[Number($('upscaler').value) === 2 ? 'nvidia' : 'amd'];
      if (!selected?.frame_generation) $('frame_generation').checked = false;
      if (!selected?.ray_reconstruction || !$('path_tracing').checked || Number($('upscaler').value) !== 2) $('ray_reconstruction').checked = false;
      dirty = JSON.stringify(choices()) !== saved || savedAuto !== autoRenderer;
}
async function detectHardware() {
  if (hardwarePending || busy || !loaded || !installed?.installed || installed.running) return;
  hardwarePending = true; updateControls();
  hardwareError = '';
  graphicsState('Checking graphics automatically…', 'checking');
  recheck = false;
  try {
    const result = await window.launcher.run('capabilities');
    if (result) applyHardware(result);
  }
  catch (error) {
    if (!/cancelled|canceled/i.test(error.message)) { hardwareError = error.message; graphicsState('Graphics check failed. Recheck or use Compatibility mode.', 'failed'); }
    else if (!recheck) graphicsState('Graphics check will resume after playing.');
  }
  finally {
    if (firstInstallCheck && !busy && !recheck) {
      firstInstallCheck = false;
      status(hardware ? 'Ready to play.' : 'Graphics check failed. Recheck or use Compatibility mode.', hardware ? 'success' : 'error');
    }
    hardwarePending = false; updateControls();
    if (recheck && !busy) { recheck = false; if (!hardware) detectHardware(); }
  }
}
function changed(event) {
  if (event.target.id === 'renderer') autoRenderer = false;
  const c = choices();
  if (c.renderer === 0) { $('upscaler').value = '0'; $('path_tracing').checked = false; $('frame_generation').checked = false; }
  if (Number($('upscaler').value) !== 2 && !compiled.amd) $('frame_generation').checked = false;
  if (!hardware?.vendors?.[Number($('upscaler').value) === 2 ? 'nvidia' : 'amd']?.frame_generation) $('frame_generation').checked = false;
  if (!$('path_tracing').checked || Number($('upscaler').value) !== 2) $('ray_reconstruction').checked = false;
  dirty = JSON.stringify(choices()) !== saved || savedAuto !== autoRenderer;
  if (lastProbe) text('capability-detail', 'Changes apply on your next launch.');
  status(dirty ? 'Changes apply on your next launch.' : 'Ready to play.'); updateControls();
}
for (const key of fields) $(key).addEventListener('change', changed);
// Switching cancels a running automatic check; it restarts for the new card.
$('gpu').addEventListener('change', () => { recheck = true; operation('gpu', 'Switching graphics card…', result => {
  if (autoRenderer) $('renderer').value = '0';
  showGpus(result.gpus); hardware = null; lastProbe = null; hardwareError = ''; $('capabilities').hidden = true;
  if (result.capabilities) applyHardware(result.capabilities);
  status('Ready to play.');
}, $('gpu').value).finally(() => { if (gpus) $('gpu').value = gpus.selected; }); });
function tab(name) {
  $('graphics-actions').hidden = name !== 'graphics' || !installed?.installed;
  for (const id of ['graphics', 'updates']) {
    $(id).hidden = id !== name; $('tab-' + id).setAttribute('aria-selected', String(id === name)); $('tab-' + id).tabIndex = id === name ? 0 : -1;
  }
  document.querySelector('.panels').scrollTop = 0;
}
for (const name of ['graphics', 'updates']) {
  $('tab-' + name).onclick = () => tab(name);
  $('tab-' + name).onkeydown = event => { if (['ArrowLeft', 'ArrowRight', 'Home', 'End'].includes(event.key)) { event.preventDefault(); const next = event.key === 'Home' ? 'graphics' : event.key === 'End' ? 'updates' : name === 'graphics' ? 'updates' : 'graphics'; tab(next); $('tab-' + next).focus(); } };
}
for (const button of document.querySelectorAll('[data-window]')) button.onclick = () => window.launcher.window(button.dataset.window);
$('probe').onclick = () => operation('probe', 'Testing your graphics configuration…', showProbe);
$('save').onclick = () => operation('save', 'Saving graphics settings…', result => { applySettings(result.settings, result); status('Graphics settings saved.', 'success'); });
async function play(safe = false) { if (busy || (!safe && $('play').disabled)) return; starting = true; await operation(safe ? 'safe' : 'play', safe ? 'Starting in Compatibility mode…' : 'Starting the game…', result => { if (!safe) { savedAuto = autoRenderer = false; saved = JSON.stringify(choices()); dirty = false; } status(result.exitCode === 0 ? 'Game closed. Ready for your next adventure.' : 'The game closed unexpectedly. Try Compatibility mode or check Logs.', result.exitCode === 0 ? '' : 'error'); }); if (!hardware) detectHardware(); }
$('play').onclick = () => installed?.installed ? play() : installUpdate(); $('safe').onclick = () => play(true);
function showUpdate(result) {
  if (restartRequired) return;
  update = result;
  const missing = installed && !installed.installed;
  text('update-title', missing ? 'Demiurges {game} is ready to install' : result.available ? 'A new release awaits' : 'You’re up to date', result);
  text('update-description', missing ? 'Choose Install Demiurges above to download the game. Graphics will be checked automatically afterwards.' : result.available ? 'Available: game {game}, launcher {launcher}. Download and install to continue.' : 'You have the latest published game and launcher versions.', result);
  $('install').hidden = missing || !result.available; $('update-dot').hidden = !result.available;
  if (!installing) {
    text('download-version', result.gameAvailable ? result.game : result.launcher);
    $('quick-update').title = window.i18n.t('Download and install') + ' ' + $('download-version').textContent;
  }
  if (result.available && !busy) status(missing ? 'Ready to install Demiurges.' : 'Update available.', 'success');
  updateControls();
}
$('check').onclick = async () => {
  if (checking) return;
  checking = true; updateControls();
  try { const result = await window.launcher.run('check'); showUpdate(result); if (!busy) status(result.available ? 'Update available.' : 'You’re up to date.', 'success'); }
  catch (error) { if (!busy) status(error.message.replace(/^Error invoking remote method '[^']+': (Error: )?/, ''), 'error'); }
  finally { checking = false; updateControls(); }
};
async function installUpdate() {
  if (busy) return;
  if (restartRequired) { window.launcher.restart(); return; }
  const firstInstall = !installed?.installed;
  installing = true; installPercent = 0; text('download-version', '0%');
  await operation('install', firstInstall ? 'Preparing your installation…' : 'Preparing your update…', async result => {
  firstInstallCheck = firstInstall && !result.restart;
  update = null; restartRequired = result.restart;
  showState(result.state); $('install').hidden = true; $('update-dot').hidden = true; $('restart').hidden = !result.restart;
  text('update-title', firstInstall ? 'Demiurges installed' : 'Update installed'); text('update-description', result.restart ? 'Restart the launcher to use the new version.' : 'Your next adventure is ready.');
  status(result.restart ? 'Update installed. Restart the launcher to finish.' : firstInstall ? 'Demiurges installed. Checking your graphics…' : 'Update installed.', 'success');
  const response = await window.launcher.run('read'); compiled = response.compiled; applySettings(response.settings, response); loaded = true;
  hardware = null; lastProbe = null;
  });
  installing = false;
  if (restartRequired) text('download-version', 'Restart');
  else if (update) text('download-version', update.gameAvailable ? update.game : update.launcher);
  updateControls(); if (!hardware) detectHardware();
}
$('install').onclick = installUpdate;
$('quick-update').onclick = installUpdate;
$('restart').onclick = () => window.launcher.restart();
$('rollback').onclick = () => operation('rollback', 'Restoring the previous game version…', async result => { showState(result); const read = await window.launcher.run('read'); compiled = read.compiled; applySettings(read.settings, read); hardware = null; lastProbe = null; status('Previous game version restored.', 'success'); });
$('cancel').onclick = () => { window.launcher.cancel(); $('cancel').disabled = true; status('Cancelling…', 'busy'); };
$('logs').onclick = () => window.launcher.logs();
document.addEventListener('keydown', event => { if (event.key === 'Enter' && event.target === document.body && !$('play').disabled) $('play').click(); });
window.launcher.onEvent(event => {
  if (event.type === 'graphics-check' && !playing) graphicsState('Checking graphics automatically… {vendor}', 'checking', event.data);
  if (event.type === 'update-check') {
    if (!installing && event.data.result) showUpdate(event.data.result);
    else if (!installing && !restartRequired && !event.data.result && !update?.available) { text('update-title', 'Unable to check for updates'); text('update-description', event.data.error); }
  }
  if (event.type === 'update-progress' && installing) {
    installPercent = Math.max(0, Math.min(100, event.data));
    text('download-version', installPercent + '%'); updateControls();
  }
  if (event.type === 'progress') status(event.data, 'busy');
  if (event.type === 'probe') showProbe(event.data);
  if (event.type === 'game-started') { playing = true; status('Opening the game window…', 'busy'); updateControls(); }
  if (event.type === 'game-window') { starting = false; status('Your adventure is running.'); updateControls(); }
});
async function initialize() {
  try {
    await window.i18n.initialize();
    const initial = await window.launcher.run('initialize');
    showState(initial.state); showGpus(initial.gpus);
    if (!installed.installed) {
      graphicsState('Graphics will be checked after installation.');
      status('Ready to install Demiurges.');
      if (update) showUpdate(update);
      return;
    }
    if (initial.error) { graphicsState('Graphics check failed. Recheck or use Compatibility mode.', 'failed'); throw Error(initial.error); }
    const response = initial.preferences; compiled = response.compiled; applySettings(response.settings, response); loaded = true;
    if (initial.capabilities) applyHardware(initial.capabilities);
    status(installed.running ? 'Close the running game to change graphics settings.' : response.recovery ? 'The last graphics startup failed. Compatibility mode is available below.' : 'Ready to play.', response.recovery ? 'error' : '');
  } catch (error) { status(error.message.replace(/^Error invoking remote method '[^']+': (Error: )?/, ''), 'error'); }
  finally { busy = false; $('cancel').disabled = false; updateControls(); if (!hardware) detectHardware(); }
}
initialize();
// A game launched outside this window may already be running when we open.
// Refresh after it exits so the player does not need to restart the launcher.
setInterval(async () => {
  if (busy || !installed?.running) return;
  busy = true;
  try {
    showState(await window.launcher.run('state'));
    if (!installed.running) { const result = await window.launcher.run('read'); compiled = result.compiled; applySettings(result.settings, result); loaded = true; status('Ready to play.'); }
  } catch (error) { status(error.message, 'error'); }
  finally { busy = false; updateControls(); if (!hardware) detectHardware(); }
}, 2000);
