// Commons/I18n.qml for sandboxed Spotlight.qml functions, pinned to English.
const Strings = require('../lib/Strings.js')

module.exports = {
  t: (...args) => Strings.translate('en', ...args),
  command: entry => entry,
  rowTitle: row => row.title,
  rowSubtitle: row => row.subtitle,
  preview: built => built
}
