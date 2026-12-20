// Optional browser regression checks for the self-contained editor.
'use strict'
const assert = require('node:assert/strict')
const fs = require('node:fs/promises')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { chromium } = require('playwright-core')

async function check(browser) {
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, acceptDownloads: true })
  page.setDefaultTimeout(5000)
  const errors = []
  page.on('pageerror', e => errors.push(e.message))
  page.on('request', r => { if (/^https?:/.test(r.url())) errors.push(r.url()) })
  const file = process.argv[2] || path.join(__dirname, '../../build/research-trees.html')
  await page.goto(pathToFileURL(file).href)
  const button = name => page.locator('[data-action="' + name + '"]').first()
  const card = id => page.locator('#tree [data-id="' + id + '"]')
  const layout = () => page.evaluate(() => toDocument())
  const original = await layout()
  assert.equal(original.prerequisiteRule, 'any')
  assert.equal(Object.values(original.factions).flatMap(f => f.cards).length, 263)
  assert.equal(Object.values(original.factions).flatMap(f => f.arrows).length, 193)
  if (process.argv[3]) {
    const submitted = JSON.parse((await fs.readFile(process.argv[3], 'utf8')).replace(/^\uFEFF/, ''))
    assert.deepEqual(original, submitted, 'Game data differs from the submitted layout')
  }
  const parents = (f, id) => original.factions[f].arrows.filter(e => e.to === id).map(e => e.from)
  assert.deepEqual(parents('Green', 'TIWK'), [])
  assert.deepEqual(parents('Red', 'KBSH'), ['KBGD'])
  assert.deepEqual(parents('Blue', 'AVEL'), ['AVMK', 'AVAS'])
  assert.deepEqual(parents('Black', 'MNHP'), [])
  assert.deepEqual(parents('Black', 'SFGS'), ['FRGS', 'DPGS'])
  assert.deepEqual(parents('Green', 'TRSN'), ['ENVM', 'GRSN', 'LASN'])
  assert.equal(await page.evaluate(() => list.filter(c => c.parents.length > 1).length), 15)
  assert.equal(await page.evaluate(() => list.filter(c => c.sketch === c.t).length), 248)
  assert.equal(await page.evaluate(() => list.some(c => parents(c).some(p => p.b !== c.b || p.t > c.t))), false)
  assert.equal(await page.evaluate(() => reviewArrows()), '')

  // A fresh tab uses a temporary browser profile, separate from the user's draft.
  await page.click('#editToggle')
  // A backwards alternative is worth flagging even with another valid parent.
  const warning = await page.evaluate(() => {
    const before = layoutState()
    cards.AVEL.parents.push('WTEL')
    const report = reviewArrows()
    restoreState(before)
    return report
  })
  assert.match(warning, /Water Elemental V → Aviak Elder II/)
  for (let i = 0; i < 2; i++) {
    for (const f of Object.keys(original.factions)) {
      await page.click('#factions [data-faction="' + f + '"]')
      const missed = await page.evaluate(() => {
        const failed = []
        for (const el of document.querySelectorAll('#tree .node')) {
          const c = cards[el.dataset.id]
          el.dispatchEvent(new PointerEvent('pointerover', { bubbles: true, pointerType: 'mouse' }))
          const effect = document.querySelector('#card-effect')
          if (effect.textContent !== c.desc[lang] || !effect.textContent.trim() ||
              document.querySelector('#peek h2').textContent !== c.name[lang] ||
              effect.getBoundingClientRect().bottom > innerHeight + 1) failed.push(c.id)
        }
        return failed
      })
      assert.deepEqual(missed, [])
    }
    await page.click('#language')
  }
  await page.click('#factions [data-faction="Green"]')
  await card('TIWK').click()
  await card('MAHO').hover()
  assert.match(await page.innerText('#card-effect'), /First Strike/)
  await page.mouse.move(2, 2)
  assert.equal(await page.innerText('#peek h2'), 'Tick Worker')
  await card('CANV').focus()
  await page.keyboard.press('Tab')
  assert.equal(await page.innerText('#peek h2'), 'Mystic Hornet')
  assert.deepEqual(await layout(), original)

  async function drag(from, to, arrow = false) {
    const start = await from.boundingBox()
    const end = await to.boundingBox()
    if (arrow) await page.keyboard.down('Control')
    await page.mouse.move(start.x + start.width / 2, start.y + 22)
    await page.mouse.down()
    await page.mouse.move(end.x + end.width / 2, end.y + 22, { steps: 7 })
    if (arrow) {
      const expected = await to.getAttribute('data-id')
      assert.equal(await page.getAttribute('#peek [data-open]', 'data-open'), expected)
    }
    await page.mouse.up()
    if (arrow) await page.keyboard.up('Control')
  }

  const slot = page.locator('#tree .slot[data-b="0"][data-t="4"]').last()
  await drag(card('TIWK'), slot)
  assert.equal(await card('TIWK').getAttribute('data-t'), '4')
  await drag(card('TIWK'), card('DRFR'))
  assert.equal(await card('TIWK').getAttribute('data-b'), '2')
  await page.keyboard.press('Control+z')
  await button('undo').click()
  assert.deepEqual(await layout(), original)

  // A same-tier link, a second output and an alternative in another banner.
  await drag(card('THIF'), card('TIWK'), true)
  await drag(card('THIF'), card('SPWB'), true)
  await drag(card('TNSA'), card('SPWB'), true)
  assert.match(await page.innerText('#peek'), /requires any one/i)
  const edited = await layout()
  const edges = edited.factions.Green.arrows
  assert.deepEqual(edges.filter(e => e.to === 'TIWK').map(e => e.from), ['THIF'])
  assert.deepEqual(edges.filter(e => e.to === 'SPWB').map(e => e.from), ['SYMB', 'THIF', 'TNSA'])
  await drag(card('TIWK'), card('THIF'), true)
  assert.deepEqual(await layout(), edited, 'An attempted cycle changed the layout')
  await drag(card('THIF'), card('TIWK'), true)
  assert.equal((await layout()).factions.Green.arrows.length, edges.length - 1)
  await button('undo').click()
  await page.click('[data-unlink="THIF TIWK"]')
  await button('undo').click()

  await button('export').click()
  assert.match(await page.innerText('.review-arrows'), /different banners/)
  const [download] = await Promise.all([page.waitForEvent('download'), button('download').click()])
  const filename = await download.path()
  assert.deepEqual(JSON.parse(await fs.readFile(filename, 'utf8')), edited)
  await page.reload()
  assert.deepEqual(await layout(), edited)
  await page.click('#editToggle')
  await button('reset').click()
  await button('clear').click()
  assert.deepEqual(await layout(), original)
  await button('import').click()
  const wrong = structuredClone(edited)
  wrong.factions.Green.cards[0] = wrong.factions.Green.cards[1]
  await page.fill('#jsonText', JSON.stringify(wrong))
  await button('apply').click()
  await page.waitForSelector('#ioStatus.bad')
  assert.deepEqual(await layout(), original)
  await page.setInputFiles('#importFile', filename)
  await page.waitForSelector('#ioStatus:not(.bad)')
  await button('apply').click()
  assert.deepEqual(await layout(), edited)
  await button('undo').click()
  assert.deepEqual(await layout(), original)
  await page.setViewportSize({ width: 1280, height: 720 })
  for (const [f, group] of Object.entries(original.factions)) {
    await page.click('#factions [data-faction="' + f + '"]')
    assert.ok(await page.locator('#board').evaluate(el => el.scrollWidth <= el.clientWidth + 1), f)
    assert.equal(await page.locator('#tree .wires path').count(), group.arrows.length)
    assert.equal(await page.locator('#starterStrip .art').count(), 4)
  }
  assert.deepEqual(errors, [])
  await page.close()

  // A tap generates a focus event as well. A hover preview must not cover
  // the next card or its remove button on a short touch screen.
  const phone = await browser.newPage({ viewport: { width: 320, height: 568 }, hasTouch: true, isMobile: true })
  phone.setDefaultTimeout(5000)
  await phone.goto(pathToFileURL(file).href)
  await phone.tap('#editToggle')
  await phone.tap('#tree [data-id="THIF"]')
  await phone.tap('[data-action="arrow"]')
  await phone.tap('#tree [data-id="THIF"]')
  await phone.tap('#tree [data-id="TIWK"]')
  await phone.tap('[data-unlink="THIF TIWK"]')
  assert.deepEqual(await phone.evaluate(() => toDocument()), original)
  console.log('Research editor passed. Both languages, hover, touch, drag, arrows, undo, local drafts and JSON.')
}

async function main() {
  const channel = process.env.BROWSER_CHANNEL || (process.platform === 'win32' ? 'msedge' : undefined)
  const browser = await chromium.launch({ channel, headless: true })
  try {
    await check(browser)
  } finally {
    await browser.close()
  }
}
main().catch(e => {
  console.error(e)
  process.exitCode = 1
})
