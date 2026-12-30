// Heroes of the Ether Expedition who beat an act's guardian and may hold that
// gate on another player's road. Plain logic over the ladder's store and
// accounts (ladder.js), checked with Node: node tools/heroes_check.mjs.
//
// A hero is sent as the account of the journey: its seed and every choice made
// on it. The server knows no cards. It sees to it that the account has the
// shape of a journey to that act; the game that gets it walks the journey
// again by the rules and only fights a hero who really comes out of it
// (ELExpeditionWitness).

export const HEROES_VERSION = 1;
export const ACTS = 3;
export const FLOORS = 8;
export const DIFFICULTIES = ['standard', 'trial_1', 'trial_2', 'trial_3', 'trial_4', 'trial_5', 'trial_6'];
// The largest request, and the most steps a journey can have.
export const MAX_BODY = 24 * 1024;
export const LONGEST = 400;
// No act is played faster than this, so nobody sends heroes faster either.
export const SEND_GAP = 15000;
// How many a game is offered for each act: it takes the first that is true.
export const OFFERED = 3;
// Among how many of the latest at a difficulty the choice is made.
export const RECENT = 100;
const STEP = /^(?:n:[1-3]-[1-8]-[1-3]|w:[1-9]\d{0,3}:[0-9]|c:[\w:.\-]{1,80})$/;
const NEMESIS = 12 * 1024;

const plain = (value) => value !== null && typeof value === 'object' && !Array.isArray(value);

// The account as it is stored, or null when it is no journey to `act`.
export function cleanAccount(act, told, fallen = false) {
  if (!plain(told) || !Number.isInteger(act) || act < 1 || act > ACTS) return null;
  const { preset, seed, difficulty, log, nemesis } = told;
  if (typeof preset !== 'string' || !/^[\w.\- ]{1,48}$/.test(preset) || !Number.isInteger(seed) || seed < 0 || seed > 0xffffffff || !DIFFICULTIES.includes(difficulty)) return null;
  if (!Array.isArray(log) || log.length > LONGEST || !log.every((step) => typeof step === 'string' && STEP.test(step))) return null;
  // A continuous road ending at a loss or at a defeated guardian.
  const rooms = log.filter((step) => step.startsWith('n:')).map((step) => step.slice(2).split('-').map(Number));
  if (rooms.at(-1)?.[0] !== act || (!fallen && rooms.length !== act * FLOORS) || !rooms.every(([chapter, floor], index) => chapter === Math.floor(index / FLOORS) + 1 && floor === (index % FLOORS) + 1)) return null;
  if (fallen ? log.at(-1).startsWith('w:') : !log.at(-1).startsWith('w:')) return null;
  const clean = { preset, seed, difficulty, log };
  if (nemesis !== undefined) {
    if (!plain(nemesis) || JSON.stringify(nemesis).length > NEMESIS) return null;
    clean.nemesis = nemesis;
  }
  return clean;
}

export class Heroes {
  constructor({ sql, ladder, now = Date.now, random = Math.random }) {
    this.sql = sql;
    this.ladder = ladder;
    this.now = now;
    this.random = random;
    sql('CREATE TABLE IF NOT EXISTS heroes (id INTEGER PRIMARY KEY AUTOINCREMENT, account INTEGER NOT NULL, act INTEGER NOT NULL, rules INTEGER NOT NULL, trial INTEGER NOT NULL, at INTEGER NOT NULL, told TEXT NOT NULL, UNIQUE (account, act))');
    ladder.onForget.push((account) => sql('DELETE FROM heroes WHERE account = ?', account));
    sql('CREATE INDEX IF NOT EXISTS gates ON heroes (rules, act, trial, id DESC)');
  }

  // `key` arrives hashed. Returns what the game is told.
  answer(packet, source = '') {
    if (!plain(packet)) return { error: 'request' };
    if (packet.v !== HEROES_VERSION) return { error: 'version' };
    switch (packet.t) {
      case 'who': return this.who(packet);
      case 'name': return this.name(packet, source);
      case 'send': return this.send(packet);
      case 'fall': return this.send(packet, true);
      case 'meet': return this.meet(packet);
    }
    return { error: 'request' };
  }

  account(key) {
    return typeof key === 'string' && key ? this.sql('SELECT id FROM accounts WHERE key = ?', key)[0]?.id ?? 0 : 0;
  }

  who({ key }) {
    const id = this.account(key);
    return { name: id ? this.ladder.name(id) : '' };
  }

  // The same accounts and nicknames as in the rated games.
  name({ key, name }, source) {
    if (typeof key !== 'string' || !key) return { error: 'request' };
    const made = this.ladder.makeAccount(key, name, source);
    return made.error ? { error: made.error } : { name: this.ladder.name(made.id) };
  }

  // The latest hero of each act takes the place of the one before.
  send({ key, act, rules, told }, fallen = false) {
    const account = this.account(key);
    if (!account) return { error: 'account' };
    const clean = cleanAccount(act, told, fallen);
    if (!clean || !Number.isInteger(rules) || rules < 17 || rules > 1000) return { error: 'hero' };
    const at = this.now();
    if (this.sql('SELECT id FROM heroes WHERE account = ? AND at > ?', account, at - SEND_GAP).length) return { error: 'wait' };
    // Negative slots keep losses separate from gate champions and older clients.
    if (fallen) act = -act;
    this.sql('DELETE FROM heroes WHERE account = ? AND act = ?', account, act);
    this.sql('INSERT INTO heroes (account, act, rules, trial, at, told) VALUES (?, ?, ?, ?, ?, ?)', account, act, rules, DIFFICULTIES.indexOf(clean.difficulty), at, JSON.stringify(clean));
    return { ok: true };
  }

  // For each act a few heroes of other players, those who won at the nearest
  // difficulty first.
  meet({ key, rules, trial, seen = [], fallen = false }) {
    if (!Number.isInteger(rules) || !Number.isInteger(trial) || trial < 0 || trial >= DIFFICULTIES.length) return { error: 'request' };
    const own = this.account(key);
    const known = new Set(Array.isArray(seen) ? seen.slice(0, 100).map(String) : []);
    const near = DIFFICULTIES.map((_, index) => index).sort((a, b) => Math.abs(a - trial) - Math.abs(b - trial) || a - b);
    const heroes = [];
    const losses = [];
    for (let act = 1; act <= ACTS; act++) {
      let found = 0;
      for (const level of near) {
        if (found >= OFFERED) break;
        const rows = this.sql('SELECT id, account FROM heroes WHERE rules = ? AND act = ? AND trial = ? ORDER BY id DESC LIMIT ?', rules, act, level, RECENT)
          .filter((row) => row.account !== own && !known.has(String(row.id)) && !known.has('p' + row.id));
        while (rows.length && found < OFFERED) {
          const [{ id, account }] = rows.splice(Math.floor(this.random() * rows.length), 1);
          const [{ told }] = this.sql('SELECT told FROM heroes WHERE id = ?', id);
          heroes.push({ id: String(id), act, name: this.ladder.name(account), told: JSON.parse(told) });
          found += 1;
        }
      }
    }
    if (fallen !== true) return { heroes };
    for (const level of near) {
      const rows = this.sql('SELECT id, account, act FROM heroes WHERE rules = ? AND act < 0 AND trial = ? ORDER BY id DESC LIMIT ?', rules, level, RECENT)
        .filter(row => row.account !== own && !known.has('f' + row.id));
      while (rows.length && losses.length < OFFERED) {
        const [{ id, account, act }] = rows.splice(Math.floor(this.random() * rows.length), 1);
        const [{ told }] = this.sql('SELECT told FROM heroes WHERE id = ?', id);
        losses.push({ id: String(id), act: -act, name: this.ladder.name(account), told: JSON.parse(told) });
      }
      if (losses.length >= OFFERED) break;
    }
    return { heroes, losses };
  }
}
