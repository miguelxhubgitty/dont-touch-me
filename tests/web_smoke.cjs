// Optional automated runtime check. Uses installed tools; never installs dependencies.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { chromium } = require(process.env.PLAYWRIGHT_MODULE_PATH || 'playwright');

(async () => {
  const [url, output] = process.argv.slice(2);
  assert(url.startsWith('http://127.0.0.1:'), 'Only local release testing is allowed');
  const programFiles = process.env.ProgramW6432 || process.env.ProgramFiles;
  const edgeRoots = [process.env['ProgramFiles(x86)'], programFiles].filter(Boolean);
  const candidates = [process.env.BROWSER_EXECUTABLE,
    ...edgeRoots.map(root => path.join(root, 'Microsoft', 'Edge', 'Application', 'msedge.exe')),
    programFiles && path.join(programFiles, 'Google', 'Chrome', 'Application', 'chrome.exe'),
    chromium.executablePath()].filter(Boolean);
  const executablePath = candidates.find(p => fs.existsSync(p));
  assert(executablePath, 'Install/configure a supported browser before runtime validation');
  const browser = await chromium.launch({ executablePath, headless: true,
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--enable-webgl'] });
  try {
    const context = await browser.newContext({ viewport: { width: 432, height: 768 }, hasTouch: true });
    const page = await context.newPage();
    const errors = [];
    const failedRequests = [];
    page.on('pageerror', error => errors.push(error.message));
    page.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()); });
    page.on('requestfailed', request => failedRequests.push(request.url()));
    // Measure what actually reaches the speakers: every connection to an AudioContext's
    // destination is routed through a transparent sink that is metered, so a bus graph
    // with no path to the destination reads silent (plans/web-audio-bus-order.md).
    await page.addInitScript(() => {
      const connect = AudioNode.prototype.connect;
      const disconnect = AudioNode.prototype.disconnect;
      const sinkFor = context => {
        if (context.__smokeSink) return context.__smokeSink;
        const sink = context.createGain();
        const meter = context.createScriptProcessor(2048, 2, 2);
        const silent = context.createGain();
        silent.gain.value = 0;
        meter.onaudioprocess = event => {
          for (let ch = 0; ch < event.inputBuffer.numberOfChannels; ch++) {
            for (const v of event.inputBuffer.getChannelData(ch)) window.__smokePeak = Math.max(window.__smokePeak, Math.abs(v));
          }
        };
        connect.call(sink, context.destination);
        connect.call(sink, meter);
        connect.call(meter, silent);
        connect.call(silent, context.destination);
        return (context.__smokeSink = sink);
      };
      window.__smokePeak = 0;
      AudioNode.prototype.connect = function (target, ...rest) {
        return connect.call(this, target instanceof AudioDestinationNode ? sinkFor(target.context) : target, ...rest);
      };
      AudioNode.prototype.disconnect = function (target, ...rest) {
        if (target instanceof AudioDestinationNode) target = sinkFor(target.context);
        return target === undefined ? disconnect.call(this) : disconnect.call(this, target, ...rest);
      };
    });
    const response = await page.goto(url, { waitUntil: 'networkidle', timeout: 90000 });
    assert.equal(response.status(), 200);
    await page.waitForFunction(() => {
      const status = document.getElementById('status');
      const canvas = document.getElementById('canvas');
      // Godot 4.7 removes the loading overlay; earlier shells hid it.
      return canvas && canvas.width > 0 && (!status || getComputedStyle(status).visibility === 'hidden');
    }, null, { timeout: 90000 });
    await page.waitForTimeout(700);
    const canvas = page.locator('#canvas');
    const first = await canvas.screenshot({ path: path.join(output, 'web-desktop.png') });
    assert(first.length > 5000, 'Game canvas must contain rendered graphics');
    const alpha = process.env.DTM_PRIVATE_ALPHA === '1';
    if (alpha) {
      assert.equal(await page.evaluate(() => window.dtmProfileLocked), true);
      const second = await context.newPage();
      await second.goto(url);
      await second.getByText(/open in another tab/).waitFor({timeout: 10000});
      assert.equal(await second.evaluate(() => Boolean(window.dtmProfileLocked)), false);
      await second.close();
    }
    // Begin a real duel. The pause menu owns Mute and Resume on this layout.
    const resetPeak = () => page.evaluate(() => { window.__smokePeak = 0; });
    const peak = () => page.evaluate(() => window.__smokePeak);
    const press = async (x, y) => {
      await canvas.click({ position: { x, y } });
      await page.waitForTimeout(300);
    };
    const pause = () => press(397, 35);
    const sound = () => press(302, 306);
    const resume = () => press(302, 462);
    await resetPeak();
    await press(216, 398);
    await page.waitForTimeout(1100);
    const after = await canvas.screenshot({ path: path.join(output, 'web-exchange.png') });
    assert(!first.equals(after), 'The first poke starts the duel');
    const audio = { initial: await peak() };
    assert(audio.initial > 0.01, 'Fresh duel starts with audible effects');
    await pause();
    await sound();
    await canvas.screenshot({ path: path.join(output, 'web-pause.png') });
    await resetPeak();
    await resume();
    await page.waitForTimeout(2600);
    audio.muted = await peak();
    assert.equal(audio.muted, 0, 'Combat is silent while muted');
    await pause();
    await resetPeak();
    await sound();
    await resume();
    await page.waitForTimeout(1600);
    audio.soundOn = await peak();
    assert(audio.soundOn > 0.01, `Re-enabled effects reach audio output (peak ${audio.soundOn})`);
    await page.setViewportSize({ width: 844, height: 390 });
    await page.waitForTimeout(500);
    await canvas.screenshot({ path: path.join(output, 'web-landscape.png') });
    await page.mouse.move(396, 90);
    await page.mouse.down();
    await page.mouse.move(425, 290, { steps: 5 });
    await page.mouse.up();
    await page.setViewportSize({ width: 390, height: 844 });
    await page.waitForTimeout(350);
    const box = await canvas.boundingBox();
    assert(box && box.width <= 390 && box.height <= 844, 'Canvas fits mobile viewport');
    await page.touchscreen.tap(box.x + box.width / 2, box.y + box.height * .52);
    await page.waitForTimeout(250);
    await canvas.screenshot({ path: path.join(output, 'web-mobile.png') });
    if (alpha) {
      await page.close();
      const returning = await context.newPage();
      returning.on('pageerror', error => errors.push(error.message));
      returning.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()); });
      returning.on('requestfailed', request => failedRequests.push(request.url()));
      await returning.goto(url);
      await returning.waitForFunction(() => window.dtmProfileLocked && !document.getElementById('status'));
      await returning.waitForTimeout(900);
      await returning.screenshot({ path: path.join(output, 'web-returning.png') });
    }
    assert.deepEqual(errors, [], 'No browser/runtime console errors');
    assert.deepEqual(failedRequests, [], 'No failed resource requests');
    fs.writeFileSync(path.join(output, 'web-smoke.json'), JSON.stringify({
      passed: true, browser: browser.version(), desktop: '432x768', mobile: '390x844', audio,
      checks: ['HTTP files', 'WebAssembly/WebGL startup', 'rendered canvas', 'click/animation',
        'duel effects audible, muted, restored', 'portrait and landscape', 'mouse swipe', 'resize', 'touch dispatch', 'no runtime errors'],
      limits: 'Automated desktop browser with software WebGL; not physical-device performance certification.'
    }, null, 2));
    console.log(`Web runtime smoke passed: desktop click, audio (peak ${audio.soundOn.toFixed(3)}), mobile-sized touch/resize, no errors.`);
  } finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });
