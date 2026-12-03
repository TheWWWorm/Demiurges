function chooseLanguage(saved, preferred = []) {
  if (saved === 'en' || saved === 'ru') return saved;
  // Follow the primary Windows display language. Other locales use English.
  return /^ru(?:-|_|$)/i.test(preferred[0] || '') ? 'ru' : 'en';
}
module.exports = { chooseLanguage };
