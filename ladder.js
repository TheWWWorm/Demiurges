// Rated games: accounts, finding an opponent, results and ratings, after the
// rules of the second game's original master server. The first game had no
// ratings; its duels are rated by the same rules, apart from the second's. Everything here
// is plain logic over an SQL store, a clock and connections, so it can be
// checked with Node: node tools/ladder_check.mjs. LadderRoom in worker.js
// gives it Cloudflare's storage, sockets and alarm.
//
// A client sends JSON objects {t: ...}; keys arrive here already hashed.
// The two players' games play the duel and each reports its result. The
// server only decides who meets whom and what the reports are worth.

export const LADDER_VERSION = 1;
export const START = 100;
export const LIMIT = 10000000;
// What can be queued for, and the rating each counts towards.
export const MODES = { duel: 'duel', same: 'sealed', separate: 'sealed', table: 'table', first_duel: 'first_duel' };
export const RATINGS = ['duel', 'sealed', 'table', 'first_duel'];
// The original's overall rating is the best of the second game's three.
const OVERALL = ['duel', 'sealed', 'table'];
// Two waiting players are matched on the closest level. Every GAP_STEP of
// waiting allows one more level of difference, and after ANYBODY any level.
export const GAP_STEP = 5000;
export const ANYBODY = 60000;
export const ACCEPT = 20000;
export const DECLINED = 60000;
// A lone claim to have won counts once the other player has been gone this
// long; one who is still connected is waited for until the match is too old.
export const REPORT_WAIT = 90000;
// How long before the first report a broken connection can still be the reason
// for it: the time to rejoin a duel, and some more.
export const BREAK_WINDOW = 240000;
export const MATCH_LIMIT = 2 * 3600000;
export const DAY = 24 * 3600000;
// Remake: the same two accounts meet at most this often in a day, and an
// address can make this many names a day, so ratings are not simply traded.
export const PAIR_LIMIT = 5;
// After this many games in a day that both say could not be played, two
// accounts are not matched again.
export const UNPLAYABLE = 2;
export const NAME_LIMIT = 5;
// A round table seats eight, or four once somebody has waited this long.
export const TABLE_WAIT = 30000;
export const TOP = 100;
const NAME = /^[\p{L}\p{N}](?:[\p{L}\p{N} _.-]{1,14})[\p{L}\p{N}]$/u;
const LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

// ---- Rating rules ------------------------------------------------------------

export function level(rating) {
  return Math.max(1, Math.floor((Math.sqrt(200 * rating + 2500) - 50) / 100));
}

export function stake(rating) {
  return Math.floor(rating / (4 * level(rating)));
}

export function clamp(rating) {
  return Math.max(START, Math.min(LIMIT, rating));
}

// What a duel changes, [a, b]. `result` is 1 when a won, -1 when b won and 0
// for a draw. Neither side risks more than twice the other's stake.
export function duelChange(ratingA, ratingB, result) {
  const ownA = stake(ratingA);
  const ownB = stake(ratingB);
  const a = Math.min(ownA, 2 * ownB);
  const b = Math.min(ownB, 2 * ownA);
  if (result > 0) return [b, -b];
  if (result < 0) return [-a, a];
  const half = Math.floor((a + b) / 2);
  return [half - a, half - b];
}

// What each seat of a round table pays in: its stake, at most three times the
// lowest one.
export function antes(ratings) {
  const own = ratings.map(stake);
  const cap = 3 * Math.min(...own);
  return own.map((value) => Math.min(value, cap));
}

// The pot's share of a win in bracket round `round` (from 0) of `seats`
// players. A later round is worth twice the one before it.
export function share(pot, seats, round, drawn = false) {
  const parts = (seats * Math.log2(seats)) / 2;
  return Math.floor((pot * 2 ** round) / (drawn ? 2 * parts : parts));
}

// ---- Names -------------------------------------------------------------------

export function cleanName(value) {
  if (typeof value !== 'string') return '';
  const name = value.normalize('NFKC').replace(/ +/g, ' ').trim();
  if (!NAME.test(name)) return '';
  // Letters of two alphabets in one name are how somebody else's is imitated.
  if (/\p{Script=Latin}/u.test(name) && /\p{Script=Cyrillic}/u.test(name)) return '';
  return name;
}

export function roomCode(random = Math.random) {
  let code = '';
  for (let i = 0; i < 6; i++) code += LETTERS[Math.floor(random() * LETTERS.length)];
  return code;
}

// ---- Brackets ----------------------------------------------------------------
// A bracket is a list of rounds of pairings [a, b, winner]: a seat, or -1 for
// nobody; the winner is null until known and -1 when nobody goes on.

export function newBracket(order) {
  const rounds = [];
  for (let size = order.length / 2; size >= 1; size /= 2) rounds.push(Array.from({ length: size }, () => [null, null, null]));
  order.forEach((seat, index) => { rounds[0][index >> 1][index & 1] = seat; });
  return rounds;
}

// Records a pairing's outcome and seats it in the next round.
export function advance(bracket, round, index, winner) {
  bracket[round][index][2] = winner;
  if (round + 1 < bracket.length) bracket[round + 1][index >> 1][index & 1] = winner;
}

// ---- The ladder --------------------------------------------------------------

export class Ladder {
  // sql(query, ...values) returns rows; send(conn, object) and
  // save(conn, state) reach a connection; now() is the time in ms.
  constructor({ sql, send, save = () => {}, now = Date.now, random = Math.random, names = NAME_LIMIT }) {
    this.names = names;
    this.sql = sql;
    this.sendTo = send;
    this.save = save;
    this.now = now;
    this.random = random;
    this.conns = new Map();
    // What else is kept under an account goes with it (heroes.js).
    this.onForget = [];
    sql('CREATE TABLE IF NOT EXISTS accounts (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, folded TEXT NOT NULL UNIQUE, key TEXT NOT NULL UNIQUE, made INTEGER NOT NULL)');
    sql('CREATE TABLE IF NOT EXISTS ratings (account INTEGER NOT NULL, kind TEXT NOT NULL, rating INTEGER NOT NULL, wins INTEGER NOT NULL DEFAULT 0, losses INTEGER NOT NULL DEFAULT 0, draws INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (account, kind))');
    sql('CREATE INDEX IF NOT EXISTS ranking ON ratings (kind, rating DESC)');
    // state: offer, open, done, void. a and b are accounts.
    sql('CREATE TABLE IF NOT EXISTS matches (id INTEGER PRIMARY KEY AUTOINCREMENT, mode TEXT NOT NULL, a INTEGER NOT NULL, b INTEGER NOT NULL, state TEXT NOT NULL, at INTEGER NOT NULL, room TEXT, yes_a INTEGER DEFAULT 0, yes_b INTEGER DEFAULT 0, said_a INTEGER, said_b INTEGER, said_at INTEGER, gone_a INTEGER DEFAULT 0, gone_b INTEGER DEFAULT 0, round_table INTEGER, round INTEGER, slot INTEGER)');
    sql('CREATE INDEX IF NOT EXISTS running ON matches (state, at)');
    sql('CREATE TABLE IF NOT EXISTS tables (id INTEGER PRIMARY KEY AUTOINCREMENT, state TEXT NOT NULL, at INTEGER NOT NULL, room TEXT NOT NULL, seats TEXT NOT NULL, paid TEXT NOT NULL, pot INTEGER NOT NULL, left INTEGER NOT NULL, bracket TEXT NOT NULL, aborted TEXT NOT NULL)');
    sql('CREATE TABLE IF NOT EXISTS signups (source TEXT NOT NULL, at INTEGER NOT NULL)');
  }

  // ---- Connections -----------------------------------------------------------

  // `state` is what save() was last given, after the server slept.
  open(conn, state = {}) {
    this.conns.set(conn, { source: '', account: 0, queue: null, ...state });
  }

  keep(conn, change) {
    const state = Object.assign(this.conns.get(conn), change);
    this.save(conn, state);
  }

  gone(conn) {
    const state = this.conns.get(conn);
    if (!this.conns.delete(conn) || !state.account || this.connected(state.account)) return;
    const at = this.now();
    this.sql("UPDATE matches SET gone_a = ? WHERE a = ? AND state = 'open'", at, state.account);
    this.sql("UPDATE matches SET gone_b = ? WHERE b = ? AND state = 'open'", at, state.account);
    for (const offer of this.sql("SELECT * FROM matches WHERE state = 'offer' AND (a = ? OR b = ?)", state.account, state.account)) this.refuse(offer, state.account);
  }

  connected(account) {
    for (const [conn, state] of this.conns) if (state.account === account) return conn;
    return null;
  }

  tell(account, message) {
    for (const [conn, state] of this.conns) if (state.account === account) this.sendTo(conn, message);
  }

  message(conn, packet) {
    const state = this.conns.get(conn);
    if (!state || !packet || typeof packet !== 'object') return;
    switch (packet.t) {
      case 'hello': return this.hello(conn, packet);
      case 'register': return this.register(conn, packet);
      case 'top': return this.top(conn, packet);
      case 'find': return this.find(conn, packet);
    }
    if (!state.account) return this.sendTo(conn, { t: 'error', code: 'account' });
    switch (packet.t) {
      case 'queue': return this.queue(conn, packet);
      case 'leave': return this.keep(conn, { queue: null });
      case 'accept': return this.answer(state.account, packet.match, true);
      case 'decline': return this.answer(state.account, packet.match, false);
      case 'report': return this.report(state.account, packet.match, packet.result);
      case 'abort': return this.abort(state.account, packet.table);
      case 'quit': return this.quit(state.account, packet.table);
      case 'forget': return this.forget(conn, state.account);
    }
  }

  // ---- Accounts --------------------------------------------------------------

  hello(conn, { v, key }) {
    if (v !== LADDER_VERSION) return this.sendTo(conn, { t: 'error', code: 'version' });
    this.sql('DELETE FROM signups WHERE at < ?', this.now() - DAY);
    const [row] = typeof key === 'string' && key ? this.sql('SELECT id FROM accounts WHERE key = ?', key) : [];
    if (!row) return this.sendTo(conn, { t: 'new' });
    this.enter(conn, row.id);
  }

  register(conn, { v, key, name }) {
    if (v !== LADDER_VERSION) return this.sendTo(conn, { t: 'error', code: 'version' });
    if (typeof key !== 'string' || !key || this.conns.get(conn).account) return;
    const made = this.makeAccount(key, name, this.conns.get(conn).source);
    if (made.error) return this.sendTo(conn, { t: 'error', code: made.error });
    this.enter(conn, made.id);
  }

  // {id} of the key's account, new or the one it already has, or {error}.
  makeAccount(key, name, source = '') {
    const wanted = cleanName(name);
    if (!wanted) return { error: 'name' };
    const [own] = this.sql('SELECT id FROM accounts WHERE key = ?', key);
    if (own) return { id: own.id };
    const folded = wanted.toLowerCase();
    if (this.sql('SELECT id FROM accounts WHERE folded = ?', folded).length) return { error: 'taken' };
    const at = this.now();
    this.sql('DELETE FROM signups WHERE at < ?', at - DAY);
    if (source && this.sql('SELECT COUNT(*) AS n FROM signups WHERE source = ?', source)[0].n >= this.names) return { error: 'names' };
    this.sql('INSERT INTO accounts (name, folded, key, made) VALUES (?, ?, ?, ?)', wanted, folded, key, at);
    if (source) this.sql('INSERT INTO signups (source, at) VALUES (?, ?)', source, at);
    return { id: this.sql('SELECT id FROM accounts WHERE key = ?', key)[0].id };
  }

  // The newest connection of an account is the one in use.
  enter(conn, account) {
    for (const [other, state] of this.conns) {
      if (other === conn || state.account !== account) continue;
      this.keep(other, { account: 0, queue: null });
      this.sendTo(other, { t: 'error', code: 'elsewhere' });
    }
    this.keep(conn, { account });
    this.sendTo(conn, this.card(account));
  }

  rating(account, kind) {
    return this.sql('SELECT rating FROM ratings WHERE account = ? AND kind = ?', account, kind)[0]?.rating ?? START;
  }

  place(rating, kind) {
    return this.sql('SELECT COUNT(*) AS n FROM ratings WHERE kind = ? AND rating > ?', kind, rating)[0].n + 1;
  }

  // An account as its owner and others see it.
  card(account) {
    const ratings = {};
    for (const kind of RATINGS) {
      const [row] = this.sql('SELECT * FROM ratings WHERE account = ? AND kind = ?', account, kind);
      const rating = row?.rating ?? START;
      ratings[kind] = { rating, level: level(rating), wins: row?.wins ?? 0, losses: row?.losses ?? 0, draws: row?.draws ?? 0, place: row ? this.place(rating, kind) : 0 };
    }
    const best = Math.max(...OVERALL.map((kind) => ratings[kind].rating));
    return { t: 'account', name: this.name(account), rating: best, level: level(best), ratings };
  }

  name(account) {
    return this.sql('SELECT name FROM accounts WHERE id = ?', account)[0]?.name ?? '';
  }

  // Returns by how much the rating really changed, which the floor limits.
  change(account, kind, amount, outcome) {
    // An account deleted in the middle of a match has nothing to change.
    if (!this.name(account)) return 0;
    const before = this.rating(account, kind);
    const after = clamp(before + amount);
    this.sql('INSERT INTO ratings (account, kind, rating) VALUES (?, ?, ?) ON CONFLICT (account, kind) DO UPDATE SET rating = excluded.rating', account, kind, after);
    if (outcome) this.sql(`UPDATE ratings SET ${outcome} = ${outcome} + 1 WHERE account = ? AND kind = ?`, account, kind);
    this.tell(account, { t: 'rated', kind, before, after });
    this.tell(account, this.card(account));
    return after - before;
  }

  top(conn, { kind }) {
    if (!RATINGS.includes(kind)) return;
    const rows = this.sql('SELECT accounts.name, ratings.* FROM ratings JOIN accounts ON accounts.id = ratings.account WHERE kind = ? ORDER BY rating DESC, wins DESC, account LIMIT ?', kind, TOP);
    this.sendTo(conn, { t: 'top', kind, rows: this.ranked(rows, kind) });
  }

  find(conn, { kind, name }) {
    if (!RATINGS.includes(kind) || typeof name !== 'string') return;
    const folded = name.normalize('NFKC').trim().toLowerCase().slice(0, 16);
    if (!folded) return this.top(conn, { kind });
    const rows = this.sql('SELECT accounts.name, ratings.* FROM ratings JOIN accounts ON accounts.id = ratings.account WHERE kind = ? AND instr(accounts.folded, ?) > 0 ORDER BY rating DESC, wins DESC, account LIMIT ?', kind, folded, TOP);
    this.sendTo(conn, { t: 'top', kind, rows: this.ranked(rows, kind) });
  }

  ranked(rows, kind) {
    return rows.map((row) => [this.place(row.rating, kind), row.name, row.rating, level(row.rating), row.wins, row.losses, row.draws]);
  }

  // The nickname, the key, the ratings and the heroes are deleted. Its games stay as
  // numbers, for the other player's sake.
  forget(conn, account) {
    if (this.busy(account)) return this.sendTo(conn, { t: 'error', code: 'busy' });
    this.sql('DELETE FROM ratings WHERE account = ?', account);
    for (const clear of this.onForget) clear(account);
    this.sql('DELETE FROM accounts WHERE id = ?', account);
    this.keep(conn, { account: 0, queue: null });
    this.sendTo(conn, { t: 'new' });
  }

  // ---- Finding an opponent ---------------------------------------------------

  // Whether the account still owes a result: an offer or a match it has not
  // reported, or a seat at a round table it can still win.
  busy(account) {
    if (this.sql("SELECT id FROM matches WHERE (state = 'offer' AND (a = ? OR b = ?)) OR (state = 'open' AND ((a = ? AND said_a IS NULL) OR (b = ? AND said_b IS NULL)))", account, account, account, account).length) return true;
    return this.sql("SELECT * FROM tables WHERE state = 'open'").some((table) => {
      const seat = JSON.parse(table.seats).indexOf(account);
      return seat >= 0 && this.alive(JSON.parse(table.bracket), seat);
    });
  }

  alive(bracket, seat) {
    let last = null;
    for (const round of bracket) for (const pairing of round) if (pairing[0] === seat || pairing[1] === seat) last = pairing;
    return last !== null && (last[2] === null || (last[2] === seat && last !== bracket.at(-1)[0]));
  }

  queue(conn, { mode, rules }) {
    const { account } = this.conns.get(conn);
    if (!Object.hasOwn(MODES, mode) || typeof rules !== 'string' || !rules || rules.length > 64) return;
    if (this.busy(account)) return this.sendTo(conn, { t: 'error', code: 'busy' });
    this.keep(conn, { queue: { mode, rules, since: this.now() } });
    this.sendTo(conn, { t: 'queued', mode });
    this.match();
  }

  waiting() {
    const now = this.now();
    const list = [];
    for (const [conn, state] of this.conns) {
      if (!state.queue || !state.account) continue;
      const waited = now - state.queue.since;
      list.push({ conn, account: state.account, ...state.queue, waited, gap: Math.floor(waited / GAP_STEP), level: level(this.rating(state.account, MODES[state.queue.mode])) });
    }
    return list.sort((one, two) => two.waited - one.waited);
  }

  // Two accounts that met too often today, or where one has just declined.
  barred(a, b) {
    const now = this.now();
    const [low, high] = [Math.min(a, b), Math.max(a, b)];
    const rows = this.sql("SELECT state, at, said_a, said_b FROM matches WHERE min(a, b) = ? AND max(a, b) = ? AND at > ? AND round_table IS NULL", low, high, now - DAY);
    if (rows.some((row) => row.state === 'refused' && row.at > now - DECLINED)) return true;
    // Two games that cannot play together would be matched for ever.
    if (rows.filter((row) => row.state === 'void' && row.said_a === 2 && row.said_b === 2).length >= UNPLAYABLE) return true;
    return rows.filter((row) => row.state === 'done' || row.state === 'open').length >= PAIR_LIMIT;
  }

  match() {
    const taken = new Set();
    const list = this.waiting();
    for (const one of list) {
      if (one.mode === 'table' || taken.has(one)) continue;
      let best = null;
      for (const two of list) {
        if (two === one || taken.has(two) || two.mode !== one.mode || two.rules !== one.rules) continue;
        const apart = Math.abs(one.level - two.level);
        if (apart > one.gap + two.gap && one.waited < ANYBODY && two.waited < ANYBODY) continue;
        if (this.barred(one.account, two.account)) continue;
        if (!best || apart < best.apart) best = { two, apart };
      }
      if (!best) continue;
      taken.add(one).add(best.two);
      this.offer(one, best.two);
    }
    this.seat(list);
  }

  offer(one, two) {
    const at = this.now();
    this.sql("INSERT INTO matches (mode, a, b, state, at, room) VALUES (?, ?, ?, 'offer', ?, ?)", one.mode, one.account, two.account, at, roomCode(this.random));
    const { id } = this.sql('SELECT MAX(id) AS id FROM matches')[0];
    for (const [own, other] of [[one, two], [two, one]]) {
      this.sendTo(own.conn, { t: 'found', match: id, mode: one.mode, name: this.name(other.account), level: other.level, seconds: ACCEPT / 1000 });
    }
    // Out of the queue until both have answered.
    for (const side of [one, two]) this.keep(side.conn, { queue: null, back: { mode: side.mode, rules: side.rules, since: side.since } });
  }

  answer(account, id, yes) {
    const [match] = this.sql("SELECT * FROM matches WHERE id = ? AND state = 'offer' AND (a = ? OR b = ?)", Number(id) || 0, account, account);
    if (!match) return;
    if (!yes) return this.refuse(match, account);
    const side = match.a === account ? 'a' : 'b';
    this.sql(`UPDATE matches SET yes_${side} = 1 WHERE id = ?`, match.id);
    if (!(side === 'a' ? match.yes_b : match.yes_a)) return;
    this.sql("UPDATE matches SET state = 'open', at = ? WHERE id = ?", this.now(), match.id);
    for (const [own, other, role] of [[match.a, match.b, 'host'], [match.b, match.a, 'guest']]) {
      this.tell(own, { t: 'go', match: match.id, mode: match.mode, room: match.room, role, name: this.name(other) });
    }
  }

  // Somebody declined, left or did not answer: the others go on waiting from
  // where they were.
  refuse(match, account) {
    this.sql("UPDATE matches SET state = 'refused', at = ? WHERE id = ?", this.now(), match.id);
    for (const side of [match.a, match.b]) {
      const conn = this.connected(side);
      if (!conn) continue;
      const { back } = this.conns.get(conn);
      const again = side !== account && account !== 0 && back;
      this.keep(conn, { queue: again ? back : null, back: null });
      this.sendTo(conn, { t: 'off', match: match.id, again: Boolean(again) });
    }
  }

  // ---- Results ---------------------------------------------------------------

  // `result` as the reporting player saw it: 1 won, 0 drew, -1 lost, and 2
  // when the other player never came or the games could not go on together.
  report(account, id, result) {
    const [match] = this.sql("SELECT * FROM matches WHERE id = ? AND state = 'open' AND (a = ? OR b = ?)", Number(id) || 0, account, account);
    if (!match || ![2, 1, 0, -1].includes(result)) return;
    const side = match.a === account ? 'a' : 'b';
    if (match[`said_${side}`] !== null) return;
    this.sql(`UPDATE matches SET said_${side} = ?, said_at = COALESCE(said_at, ?) WHERE id = ?`, result, this.now(), match.id);
    this.judge(this.sql('SELECT * FROM matches WHERE id = ?', match.id)[0]);
  }

  // Settles a match when the reports allow it. The result is from a's side.
  judge(match, late = false) {
    const { said_a: a, said_b: b } = match;
    if (a === null && b === null) return late ? this.settle(match, null) : undefined;
    // Nobody claims a loss that was not one.
    if (a === -1 && b !== -1) return this.settle(match, -1);
    if (b === -1 && a !== -1) return this.settle(match, 1);
    if (a !== null && b !== null) {
      if (a === 0 && b === 0) return this.settle(match, 0);
      // Both say the other one left: it was the one whose connection broke.
      // A short break earlier in the match has nothing to do with it.
      const broke = [match.gone_a, match.gone_b].map((at) => Boolean(at) && at >= match.said_at - BREAK_WINDOW);
      return this.settle(match, a === 1 && b === 1 && broke[0] !== broke[1] ? (broke[0] ? -1 : 1) : null);
    }
    if (!late) return;
    const [said, side] = a !== null ? [a, 1] : [b, -1];
    // Waiting in vain wins nothing in a duel, but is a walkover at a table.
    if (said === 2) return this.settle(match, match.round_table !== null ? side : null);
    this.settle(match, said * side);
  }

  settle(match, result) {
    this.sql('UPDATE matches SET state = ?, at = ? WHERE id = ?', result === null ? 'void' : 'done', this.now(), match.id);
    if (match.round_table !== null) return this.settleSeat(match, result);
    if (result === null) {
      for (const side of [match.a, match.b]) this.tell(side, { t: 'void', match: match.id });
      return;
    }
    const kind = MODES[match.mode];
    const [a, b] = duelChange(this.rating(match.a, kind), this.rating(match.b, kind), result);
    this.change(match.a, kind, a, ['losses', 'draws', 'wins'][result + 1]);
    this.change(match.b, kind, b, ['wins', 'draws', 'losses'][result + 1]);
  }

  // ---- Round tables ----------------------------------------------------------

  seat(list) {
    const byRules = new Map();
    for (const one of list) if (one.mode === 'table') byRules.set(one.rules, [...(byRules.get(one.rules) ?? []), one]);
    for (const players of byRules.values()) {
      while (players.length >= 4) {
        const size = players.length >= 8 ? 8 : 4;
        if (size === 4 && players[0].waited < TABLE_WAIT) break;
        this.openTable(players.splice(0, size));
      }
    }
  }

  openTable(players) {
    const now = this.now();
    const seats = players.map((player) => player.account);
    const ratings = seats.map((account) => this.rating(account, 'table'));
    const paid = antes(ratings);
    const pot = paid.reduce((sum, value) => sum + value, 0);
    const order = seats.map((_, seat) => seat);
    for (let i = order.length - 1; i > 0; i--) {
      const j = Math.floor(this.random() * (i + 1));
      [order[i], order[j]] = [order[j], order[i]];
    }
    const room = roomCode(this.random);
    // Paid back as it was taken: somebody at the floor has paid nothing.
    const taken = players.map((player, seat) => {
      this.keep(player.conn, { queue: null });
      return -this.change(player.account, 'table', -paid[seat], '');
    });
    this.sql("INSERT INTO tables (state, at, room, seats, paid, pot, left, bracket, aborted) VALUES ('open', ?, ?, ?, ?, ?, ?, ?, '[]')", now, room, JSON.stringify(seats), JSON.stringify(taken), pot, pot, JSON.stringify(newBracket(order)));
    const { id } = this.sql('SELECT MAX(id) AS id FROM tables')[0];
    const names = seats.map((account) => this.name(account));
    players.forEach((player, seat) => {
      this.sendTo(player.conn, { t: 'table', table: id, room, seat, names, levels: ratings.map(level), pot });
    });
    this.pairUp(id);
  }

  // Opens every pairing whose two players are known, and passes over those
  // where one of them, or both, will never come.
  pairUp(id) {
    let [table] = this.sql('SELECT * FROM tables WHERE id = ?', id);
    const seats = JSON.parse(table.seats);
    const bracket = JSON.parse(table.bracket);
    for (let round = 0; round < bracket.length; round++) {
      for (let slot = 0; slot < bracket[round].length; slot++) {
        const [a, b, winner] = bracket[round][slot];
        if (winner !== null || a === null || b === null) continue;
        if (a < 0 || b < 0) {
          const alone = Math.max(a, b);
          advance(bracket, round, slot, alone);
          if (alone >= 0) this.pay(table, seats[alone], share(table.pot, seats.length, round), '');
          continue;
        }
        if (this.sql('SELECT id FROM matches WHERE round_table = ? AND round = ? AND slot = ?', id, round, slot).length) continue;
        this.sql("INSERT INTO matches (mode, a, b, state, at, room, round_table, round, slot) VALUES ('table', ?, ?, 'open', ?, ?, ?, ?, ?)", seats[a], seats[b], this.now(), roomCode(this.random), id, round, slot);
      }
    }
    this.sql('UPDATE tables SET bracket = ? WHERE id = ?', JSON.stringify(bracket), id);
    this.showTable(id);
    if (bracket.at(-1)[0][2] !== null) this.closeTable(id);
  }

  // The bracket, and to each player the match that is theirs now.
  showTable(id) {
    const [table] = this.sql('SELECT * FROM tables WHERE id = ?', id);
    const seats = JSON.parse(table.seats);
    const open = this.sql("SELECT * FROM matches WHERE round_table = ? AND state = 'open'", id);
    seats.forEach((account, seat) => {
      const own = open.find((match) => match.a === account || match.b === account);
      const pair = own ? { match: own.id, room: own.room, role: own.a === account ? 'host' : 'guest', other: seats.indexOf(own.a === account ? own.b : own.a), round: own.round } : null;
      this.tell(account, { t: 'bracket', table: id, seat, bracket: JSON.parse(table.bracket), pair });
    });
  }

  pay(table, account, amount, outcome) {
    this.sql('UPDATE tables SET left = left - ? WHERE id = ?', amount, table.id);
    this.change(account, 'table', amount, outcome);
  }

  settleSeat(match, result) {
    const [table] = this.sql('SELECT * FROM tables WHERE id = ?', match.round_table);
    if (table.state !== 'open') return;
    const seats = JSON.parse(table.seats);
    const bracket = JSON.parse(table.bracket);
    // A drawn match, or one that cannot be judged, sends both home.
    const winner = result === 1 ? match.a : result === -1 ? match.b : 0;
    advance(bracket, match.round, match.slot, winner ? seats.indexOf(winner) : -1);
    this.sql('UPDATE tables SET bracket = ? WHERE id = ?', JSON.stringify(bracket), table.id);
    if (winner) {
      this.pay(table, winner, share(table.pot, seats.length, match.round), 'wins');
      this.change(winner === match.a ? match.b : match.a, 'table', 0, 'losses');
    } else if (match.said_a !== null || match.said_b !== null) {
      const half = share(table.pot, seats.length, match.round, true);
      for (const account of [match.a, match.b]) this.pay(table, account, half, 'draws');
    }
    this.pairUp(table.id);
  }

  // The table could not be played (the host never opened it, or left before
  // the draft was over). Once more than half say so, everybody is paid back.
  abort(account, id) {
    const [table] = this.sql("SELECT * FROM tables WHERE id = ? AND state = 'open'", Number(id) || 0);
    if (!table) return;
    const seats = JSON.parse(table.seats);
    const aborted = JSON.parse(table.aborted);
    if (!seats.includes(account) || aborted.includes(account)) return;
    aborted.push(account);
    this.sql('UPDATE tables SET aborted = ? WHERE id = ?', JSON.stringify(aborted), table.id);
    if (aborted.length * 2 <= seats.length || this.sql("SELECT id FROM matches WHERE round_table = ? AND (state = 'done' OR said_at IS NOT NULL)", table.id).length) return;
    this.sql("UPDATE matches SET state = 'void' WHERE round_table = ?", table.id);
    JSON.parse(table.paid).forEach((amount, seat) => this.pay(table, seats[seat], amount, ''));
    this.closeTable(table.id);
  }

  // A player who leaves the table loses the match in hand.
  quit(account, id) {
    for (const match of this.sql("SELECT * FROM matches WHERE round_table = ? AND state = 'open' AND (a = ? OR b = ?)", Number(id) || 0, account, account)) this.report(account, match.id, -1);
  }

  closeTable(id) {
    this.sql("UPDATE tables SET state = 'done' WHERE id = ?", id);
    const [table] = this.sql('SELECT * FROM tables WHERE id = ?', id);
    for (const account of JSON.parse(table.seats)) this.tell(account, { t: 'closed', table: id });
  }

  // ---- The clock -------------------------------------------------------------

  // Does what is due and returns when to come back, 0 for no need.
  tick() {
    const now = this.now();
    for (const offer of this.sql("SELECT * FROM matches WHERE state = 'offer' AND at <= ?", now - ACCEPT)) {
      // The one who did accept keeps waiting; two silent players do not.
      this.refuse(offer, offer.yes_a ? offer.b : offer.yes_b ? offer.a : 0);
    }
    for (const match of this.sql("SELECT * FROM matches WHERE state = 'open'")) {
      if (now - match.at >= MATCH_LIMIT) {
        this.judge(match, true);
        continue;
      }
      if (match.said_at === null) {
        // A table's match nobody can report, as both players are gone.
        if (match.round_table !== null && this.left(match, 'a', now) && this.left(match, 'b', now)) this.judge(match, true);
        continue;
      }
      if (now - match.said_at >= REPORT_WAIT && this.left(match, match.said_a === null ? 'a' : 'b', now)) this.judge(match, true);
    }
    this.match();
    // Old rows are only needed to count a pair's games of the day.
    this.sql("DELETE FROM matches WHERE state IN ('done', 'void', 'refused') AND at < ? AND (round_table IS NULL OR round_table IN (SELECT id FROM tables WHERE state = 'done'))", now - 2 * DAY);
    this.sql("DELETE FROM tables WHERE state = 'done' AND at < ?", now - 2 * DAY);
    const next = this.pending();
    return next ? now + next : 0;
  }

  // How soon the clock has to be looked at again, 0 when nobody waits or plays.
  pending() {
    if (this.waiting().length || this.sql("SELECT id FROM matches WHERE state = 'offer' LIMIT 1").length) return GAP_STEP;
    return this.sql("SELECT id FROM matches WHERE state = 'open' LIMIT 1").length ? 6 * GAP_STEP : 0;
  }

  // Whether a player has been away long enough to be counted out.
  left(match, side, now) {
    return !this.connected(match[side]) && now - Math.max(match.at, match[`gone_${side}`] || 0) >= REPORT_WAIT;
  }
}
