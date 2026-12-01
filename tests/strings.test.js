const test = require('node:test')
const assert = require('node:assert')
const Strings = require('../lib/Strings.js')
const Commands = require('../lib/Commands.js')
const fs = require('node:fs')
const path = require('node:path')

const it = (...args) => Strings.translate('it', ...args)

test('the session locale picks the language', () => {
  assert.strictEqual(Strings.language(['', '', '', 'it_IT.UTF-8']), 'it')
  assert.strictEqual(Strings.language(['it:en']), 'it')
  assert.strictEqual(Strings.language(['en_US.UTF-8', 'it_IT.UTF-8']), 'en')
  assert.strictEqual(Strings.language([]), 'en')
})

test('sentences with variable parts, joined captions and templates', () => {
  assert.strictEqual(it('Search Google for “dark”'), 'Cerca “dark” su Google')
  assert.strictEqual(it('Connected · 70% signal · Open'), 'Connesso · segnale 70% · Apri')
  assert.strictEqual(it('Notify tomorrow at 09:00 · in 20 min'), 'Avviso domani alle 09:00 · tra 20 min')
  assert.strictEqual(it('Loading listening ports…'), 'Caricamento porte in ascolto…')
  assert.strictEqual(it('%1 of %2 completed', 1, 3), '1 di 3 completati')
  assert.strictEqual(Strings.translate('en', '%1 of %2 completed', 1, 3), '1 of 3 completed')
  assert.strictEqual(it('/home/me/Open'), '/home/me/Open')
})

test('content rows keep their own words', () => {
  const file = { key: 'file:/x/Open', kind: 'file', title: 'Open', subtitle: 'Default' }
  assert.strictEqual(Strings.rowTitle('it', file), 'Open')
  assert.strictEqual(Strings.rowSubtitle('it', file), 'Default')
  const hint = { key: 'reminder.none', kind: 'noop', title: 'No active reminders', subtitle: '' }
  assert.strictEqual(Strings.rowTitle('it', hint), 'Nessun promemoria attivo')
})

test('every command is translated and still found by its English name', () => {
  // Product names stay as they are.
  const names = ['GitHub', 'Gmail', 'Google Calendar']
  for (const entry of Commands.commands().concat(Commands.quicklinks())) {
    if (!names.includes(entry.title)) assert.ok(entry.title in Strings.IT, entry.title)
    const local = Strings.command('it', entry)
    assert.ok(local.keywords.includes(entry.title.toLowerCase()), entry.title)
    assert.strictEqual(local.key, entry.key)
  }
})

test('every literal the interface asks to translate has an Italian entry', () => {
  const root = path.join(__dirname, '..')
  const files = ['Spotlight.qml'].concat(['artifacts', 'components', 'panels']
    .flatMap(dir => fs.readdirSync(path.join(root, 'ui', dir)).map(file => `ui/${dir}/${file}`)))
  // Words that read the same in Italian.
  const same = new Set(['AI', 'Web'])
  const missing = []
  for (const file of files) {
    const source = fs.readFileSync(path.join(root, file), 'utf8')
    for (const match of source.matchAll(/I18n\.t\(("(?:[^"\\]|\\.)*")/g)) {
      const text = JSON.parse(match[1])
      if (!same.has(text) && it(text) === text) missing.push(`${file}: ${text}`)
    }
  }
  assert.deepStrictEqual(missing, [])
})
