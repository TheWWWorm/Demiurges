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
// Scoreboards: the best result of each player on a day's road, and the best on
// ordinary ones. The points are counted here from the choices, the same way as
// in the game (ELExpeditionScore): change both together.
export const SCORE = { room: 10, win: 40, elite: 30, swiftRounds: 15, swift: 2, guardian: 150, road: 500, trialPercent: 20 };
export const LAST_FLOOR = [8, 8, 8, 3];
export const BOARD_ROWS = 50;
// Days a daily board is kept, and how long after its day it takes results: a
// road begun before midnight ends after it, and a game may have been offline.
export const BOARD_DAYS = 40;
export const DAY_GRACE = 12 * 3600 * 1000;
const DAY = 24 * 3600 * 1000;
const ROAD_STEP = /^(?:n:[1-4]-[1-8]-[1-3]|w:[1-9]\d{0,3}:[0-9]|c:[\w:.\-]{1,80})$/;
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

// {score, act, floor, won, beyond}, or null for no journey from its start on.
export function countScore(log, trial) {
  let act = 1, floor = 0, beaten = false, elite = false, points = 0, won = false, beyond = false;
  for (const step of log) {
    if (step.startsWith('n:')) {
      const [chapter, room] = step.slice(2).split('-').map(Number);
      const last = floor === LAST_FLOOR[act - 1];
      if (last && (!beaten || act === LAST_FLOOR.length)) return null;
      if (floor > 0) points += SCORE.room;
      if (last) act += 1;
      floor = last ? 1 : floor + 1;
      if (chapter !== act || room !== floor) return null;
      beaten = false;
      elite = false;
    } else if (step.startsWith('c:elite:')) elite = true;
    else if (step.startsWith('w:')) {
      if (!floor || beaten) return null;
      beaten = true;
      points += SCORE.win + (elite ? SCORE.elite : 0) + SCORE.swift * Math.max(0, SCORE.swiftRounds - Number(step.split(':')[1]));
      if (floor === LAST_FLOOR[act - 1]) {
        points += SCORE.guardian * act;
        if (act === 3) { won = true; points += SCORE.road; }
        if (act === 4) beyond = true;
      }
    }
  }
  return { score: Math.floor((points * (100 + SCORE.trialPercent * trial)) / 100), act, floor, won, beyond };
}

const dayStart = (day) => (typeof day === 'string' && /^\d{4}-\d\d-\d\d$/.test(day) ? Date.parse(day + 'T00:00:00Z') : NaN);
const dayOf = (time) => new Date(time).toISOString().slice(0, 10);

// The seed and the level of a day's road, from the digest of its name
// (ELExpeditionDaily.road): SHA-256 of dayName(day), as bytes.
export const dayName = (day) => 'demiurges-daily-road-' + day;
export const dayRoad = (digest) => ({
  seed: (digest[0] | (digest[1] << 8) | (digest[2] << 16) | (digest[3] << 24)) >>> 0,
  difficulty: DIFFICULTIES[digest[6] % 4],
});

export class Heroes {
  constructor({ sql, ladder, now = Date.now, random = Math.random }) {
    this.sql = sql;
    this.ladder = ladder;
    this.now = now;
    this.random = random;
    sql('CREATE TABLE IF NOT EXISTS heroes (id INTEGER PRIMARY KEY AUTOINCREMENT, account INTEGER NOT NULL, act INTEGER NOT NULL, rules INTEGER NOT NULL, trial INTEGER NOT NULL, at INTEGER NOT NULL, told TEXT NOT NULL, UNIQUE (account, act))');
    ladder.onForget.push((account) => sql('DELETE FROM heroes WHERE account = ?', account));
    sql('CREATE TABLE IF NOT EXISTS scores (id INTEGER PRIMARY KEY AUTOINCREMENT, account INTEGER NOT NULL, board TEXT NOT NULL, score INTEGER NOT NULL, act INTEGER NOT NULL, floor INTEGER NOT NULL, won INTEGER NOT NULL, trial INTEGER NOT NULL, preset TEXT NOT NULL, rules INTEGER NOT NULL, at INTEGER NOT NULL, told TEXT NOT NULL, UNIQUE (account, board))');
    sql('CREATE INDEX IF NOT EXISTS places ON scores (board, score DESC, at)');
    ladder.onForget.push((account) => sql('DELETE FROM scores WHERE account = ?', account));
    sql('CREATE INDEX IF NOT EXISTS gates ON heroes (rules, act, trial, id DESC)');
  }

  // `key` arrives hashed, and for a day's result `digest` is the SHA-256 of
  // dayName(board). Returns what the game is told.
  answer(packet, source = '', digest = null) {
    if (!plain(packet)) return { error: 'request' };
    if (packet.v !== HEROES_VERSION) return { error: 'version' };
    switch (packet.t) {
      case 'who': return this.who(packet);
      case 'name': return this.name(packet, source);
      case 'send': return this.send(packet);
      case 'fall': return this.send(packet, true);
      case 'meet': return this.meet(packet);
      case 'score': return this.score(packet, digest);
      case 'board': return this.board(packet);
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

  // The result of a finished journey, on the board of its day or, with an
  // empty `board`, on that of ordinary roads. Only a better one counts.
  score({ key, board = '', rules, told }, digest) {
    const account = this.account(key);
    if (!account) return { error: 'account' };
    if (!plain(told) || !Number.isInteger(rules) || rules < 17 || rules > 1000) return { error: 'score' };
    const { preset, seed, difficulty, log } = told;
    if (typeof preset !== 'string' || !/^[\w.\- ]{1,48}$/.test(preset) || !Number.isInteger(seed) || seed < 0 || seed > 0xffffffff || !DIFFICULTIES.includes(difficulty)) return { error: 'score' };
    if (!Array.isArray(log) || log.length > LONGEST || !log.every((step) => typeof step === 'string' && ROAD_STEP.test(step))) return { error: 'score' };
    const now = this.now();
    if (board !== '') {
      const start = dayStart(board);
      if (Number.isNaN(start) || dayOf(start) !== board || start > now || !digest) return { error: 'score' };
      if (now >= start + DAY + DAY_GRACE) return { error: 'late' };
      const road = dayRoad(digest);
      if (road.seed !== seed || road.difficulty !== difficulty) return { error: 'score' };
    }
    const trial = DIFFICULTIES.indexOf(difficulty);
    const counted = countScore(log, trial);
    if (!counted || !counted.floor) return { error: 'score' };
    const [before] = this.sql('SELECT score FROM scores WHERE account = ? AND board = ?', account, board);
    if (!before || before.score < counted.score) {
      this.sql('DELETE FROM scores WHERE account = ? AND board = ?', account, board);
      this.sql('INSERT INTO scores (account, board, score, act, floor, won, trial, preset, rules, at, told) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        account, board, counted.score, counted.act, counted.floor, Number(counted.won) + Number(counted.beyond), trial, preset, rules, now, JSON.stringify({ preset, seed, difficulty, log }));
      this.sql("DELETE FROM scores WHERE board <> '' AND board < ?", dayOf(now - BOARD_DAYS * DAY));
    }
    return { ok: true, ...this.own(account, board) };
  }

  own(account, board) {
    const [mine] = this.sql('SELECT id, score, at FROM scores WHERE account = ? AND board = ?', account, board);
    if (!mine) return null;
    const [{ n }] = this.sql('SELECT COUNT(*) AS n FROM scores WHERE board = ? AND (score > ? OR (score = ? AND (at < ? OR (at = ? AND id < ?))))', board, mine.score, mine.score, mine.at, mine.at, mine.id);
    return { place: n + 1, score: mine.score };
  }

  board({ key, board = '' }) {
    if (board !== '' && Number.isNaN(dayStart(board))) return { error: 'request' };
    const account = this.account(key);
    const rows = this.sql('SELECT account, score, act, floor, won, trial, preset FROM scores WHERE board = ? ORDER BY score DESC, at, id LIMIT ?', board, BOARD_ROWS)
      .map((row) => ({ name: this.ladder.name(row.account), score: row.score, act: row.act, floor: row.floor, won: row.won > 0, beyond: row.won > 1, trial: row.trial, preset: row.preset, you: row.account === account }));
    const [{ n }] = this.sql('SELECT COUNT(*) AS n FROM scores WHERE board = ?', board);
    return { rows, total: n, own: account ? this.own(account, board) : null };
  }

  // For each act a few heroes of other players, those who won at the nearest
  // difficulty first. Once a player has met them all, they come again: few
  // have come this far, and an empty gate is no better.
  meet({ key, rules, trial, seen = [], fallen = false }) {
    if (!Number.isInteger(rules) || !Number.isInteger(trial) || trial < 0 || trial >= DIFFICULTIES.length) return { error: 'request' };
    const own = this.account(key);
    const known = new Set(Array.isArray(seen) ? seen.slice(0, 100).map(String) : []);
    const near = DIFFICULTIES.map((_, index) => index).sort((a, b) => Math.abs(a - trial) - Math.abs(b - trial) || a - b);
    const heroes = [];
    const losses = [];
    const met = (row) => known.has(String(row.id)) || known.has('p' + row.id);
    for (let act = 1; act <= ACTS; act++) {
      let found = 0;
      for (const [again, level] of [false, true].flatMap((again) => near.map((level) => [again, level]))) {
        if (found >= OFFERED || (again && found > 0)) break;
        const rows = this.sql('SELECT id, account FROM heroes WHERE rules = ? AND act = ? AND trial = ? ORDER BY id DESC LIMIT ?', rules, act, level, RECENT)
          .filter((row) => row.account !== own && met(row) === again);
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
