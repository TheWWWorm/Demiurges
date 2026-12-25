// Checks the rated games' server rules (ladder.js) without a Worker runtime:
//
//   node tools/ladder_check.mjs
import { DatabaseSync } from 'node:sqlite';
import { Ladder, level, stake, duelChange, antes, share, cleanName, newBracket, advance, LADDER_VERSION, PAIR_LIMIT, UNPLAYABLE, NAME_LIMIT, ACCEPT, ANYBODY, GAP_STEP, REPORT_WAIT, BREAK_WINDOW, MATCH_LIMIT, TABLE_WAIT, DAY } from '../ladder.js';

const failures = [];
function check(ok, what) {
  console.log((ok ? 'PASS: ' : 'FAIL: ') + what);
  if (!ok) failures.push(what);
}
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// --- Rating rules
check(level(100) === 1 && level(299) === 1 && level(300) === 2 && level(600) === 3 && level(5500) === 10, 'levels follow the rating');
check(stake(100) === 25 && stake(300) === 37 && stake(5500) === 137, 'the stake is the rating over four levels');
check(same(duelChange(100, 100, 1), [25, -25]) && same(duelChange(100, 100, -1), [-25, 25]) && same(duelChange(100, 100, 0), [0, 0]), 'equal players play for 25 points');
check(same(duelChange(5500, 100, -1), [-50, 50]) && same(duelChange(5500, 100, 1), [25, -25]), 'nobody risks more than twice the other stake');
check(same(duelChange(5500, 100, 0), [-13, 12]), 'a draw shares the pot');
check(same(antes([100, 100, 100, 5500]), [25, 25, 25, 75]), 'a table caps what a strong player pays in');
for (const seats of [4, 8]) {
  let total = 0;
  for (let round = 0; round < Math.log2(seats); round++) total += (seats / 2 ** (round + 1)) * share(seats * 24, seats, round);
  check(total === seats * 24, `the pot of ${seats} is paid out whole (${total})`);
}
check(cleanName('  Demi  Urg ') === 'Demi Urg' && cleanName('Витал-1') === 'Витал-1', 'names in either alphabet pass');
check(['', 'ab', 'a'.repeat(17), 'Витaл', '<b>x</b>', 'a\nbc', ' . ', null, 5].every((name) => cleanName(name) === ''), 'other names do not');
const tree = newBracket([2, 0, 3, 1]);
advance(tree, 0, 0, 0);
advance(tree, 0, 1, 3);
check(same(tree, [[[2, 0, 0], [3, 1, 3]], [[0, 3, null]]]), 'winners meet in the next round');

// --- A server with a store, a clock and mailboxes
function server() {
  const db = new DatabaseSync(':memory:');
  const box = { time: 1_800_000_000_000, mail: new Map(), saved: new Map() };
  const make = () => new Ladder({
    sql: (query, ...values) => db.prepare(query).all(...values),
    send: (conn, message) => box.mail.get(conn).push(message),
    save: (conn, state) => box.saved.set(conn, structuredClone(state)),
    now: () => box.time,
    random: () => 0.4,
  });
  box.ladder = make();
  // The server sleeps and wakes with nothing but the store and the sockets.
  box.sleep = () => {
    box.ladder = make();
    for (const [conn, state] of box.saved) box.ladder.open(conn, state);
  };
  box.join = (name, source = name) => {
    box.mail.set(name, []);
    box.ladder.open(name, { source });
    box.ladder.message(name, { t: 'hello', v: LADDER_VERSION, key: 'key ' + name });
    if (box.last(name, 'new')) box.ladder.message(name, { t: 'register', v: LADDER_VERSION, key: 'key ' + name, name });
    return name;
  };
  box.leave = (name) => { box.saved.delete(name); box.ladder.gone(name); };
  box.say = (name, message) => box.ladder.message(name, message);
  box.last = (name, type) => box.mail.get(name).findLast((message) => message.t === type);
  box.wait = (ms) => { box.time += ms; return box.ladder.tick(); };
  box.rating = (name, kind) => box.last(name, 'account').ratings[kind].rating;
  box.set = (name, kind, rating) => db.prepare('INSERT OR REPLACE INTO ratings (account, kind, rating) SELECT id, ?, ? FROM accounts WHERE name = ?').run(kind, rating, name);
  // Queues both and accepts for both; returns the match id.
  box.meet = (a, b, mode = 'duel') => {
    for (const name of [a, b]) box.say(name, { t: 'queue', mode, rules: 'r' });
    const found = box.last(a, 'found');
    for (const name of [a, b]) box.say(name, { t: 'accept', match: found?.match });
    return found?.match;
  };
  return box;
}

// --- Accounts
{
  const s = server();
  s.join('Alpha');
  check(s.last('Alpha', 'account')?.name === 'Alpha' && s.rating('Alpha', 'duel') === 100, 'a new name starts at 100');
  s.leave('Alpha');
  s.join('Alpha');
  check(s.mail.get('Alpha').length === 1 && s.last('Alpha', 'account').name === 'Alpha', 'the key brings the account back');
  s.mail.set('x', []);
  s.ladder.open('x');
  s.say('x', { t: 'register', v: LADDER_VERSION, key: 'other', name: 'ALPHA' });
  check(s.last('x', 'error')?.code === 'taken', 'a name is taken in any case of letters');
  s.say('x', { t: 'queue', mode: 'duel', rules: 'r' });
  check(s.last('x', 'error')?.code === 'account', 'nobody plays rated without an account');
  s.say('x', { t: 'hello', v: 99, key: 'key Alpha' });
  check(s.last('x', 'error')?.code === 'version', 'another protocol version is refused');
  s.say('x', { t: 'hello', v: LADDER_VERSION, key: 'key Alpha' });
  check(s.last('Alpha', 'error')?.code === 'elsewhere' && s.last('x', 'account')?.name === 'Alpha', 'the newest connection takes the account over');
  s.say('x', { t: 'forget' });
  check(s.last('x', 'new') && !s.last('x', 'top'), 'an account can be deleted');
  s.say('x', { t: 'register', v: LADDER_VERSION, key: 'other', name: 'Alpha' });
  check(s.last('x', 'account').name === 'Alpha', 'and its name is free again');
  for (let i = 0; i <= NAME_LIMIT; i++) s.join('Clone ' + i, 'one address');
  check(s.last('Clone ' + NAME_LIMIT, 'error')?.code === 'names' && s.last('Clone 0', 'account'), 'one address makes only a few names a day');
  for (const bad of [null, 5, 'x', [], {}, { t: 'queue' }, { t: 'queue', mode: 'constructor', rules: 'r' }, { t: 'report', match: 'x', result: 1 }, { t: 'top', kind: 'x' }, { t: 'accept' }, { t: 'find', kind: 'duel', name: {} }]) s.say('x', bad);
  check(true, 'nonsense is ignored');
}

// --- Deleted accounts
{
  const s = server();
  s.join('Old one'); s.join('Old two');
  for (const conn of ['Old one', 'Old two']) s.say(conn, { t: 'queue', mode: 'duel', rules: 'r' });
  s.say('Old one', { t: 'decline', match: s.last('Old one', 'found').match });
  for (const conn of ['Old one', 'Old two']) s.say(conn, { t: 'forget' });
  s.join('New one'); s.join('New two');
  for (const conn of ['New one', 'New two']) s.say(conn, { t: 'queue', mode: 'duel', rules: 'r' });
  check(s.last('New one', 'found') && s.last('New two', 'found'), 'new players do not inherit what deleted ones did');
}

// --- Matching
{
  const s = server();
  for (const name of ['Alpha', 'Beta', 'Gamma']) s.join(name);
  s.set('Beta', 'duel', 5500);
  s.say('Alpha', { t: 'queue', mode: 'duel', rules: 'r' });
  s.say('Beta', { t: 'queue', mode: 'duel', rules: 'r' });
  s.say('Gamma', { t: 'queue', mode: 'same', rules: 'r' });
  check(!s.last('Alpha', 'found'), 'levels far apart, and other modes, are not matched at once');
  s.wait(4 * GAP_STEP);
  check(!s.last('Alpha', 'found'), 'nor after a short wait');
  s.wait(GAP_STEP);
  check(s.last('Alpha', 'found')?.name === 'Beta' && s.last('Beta', 'found')?.level === 1, 'each five seconds of waiting widens the search');
  const first = s.last('Alpha', 'found').match;
  s.say('Alpha', { t: 'accept', match: first });
  s.say('Beta', { t: 'decline', match: first });
  check(s.last('Alpha', 'off').again && !s.last('Beta', 'off').again && !s.last('Alpha', 'go'), 'a refusal sends only the willing player back to the queue');
  s.say('Beta', { t: 'queue', mode: 'duel', rules: 'r' });
  s.wait(GAP_STEP);
  check(s.last('Alpha', 'found').match === first, 'the two are not offered to each other again right away');
  s.say('Gamma', { t: 'queue', mode: 'duel', rules: 'other game' });
  s.wait(ANYBODY);
  check(s.last('Alpha', 'found').match !== first && !s.last('Gamma', 'found'), 'after a minute anybody will do, with the same rules');
  s.wait(ACCEPT);
  check(!s.last('Alpha', 'off').again && s.ladder.waiting().length === 1, 'two silent players leave the queue');
  check(!s.mail.get('Gamma').some((message) => message.t === 'go'), 'nobody is started without accepting');
}

// --- Results
{
  const s = server();
  for (const name of ['Alpha', 'Beta']) s.join(name);
  let match = s.meet('Alpha', 'Beta');
  const [go, come] = [s.last('Alpha', 'go'), s.last('Beta', 'go')];
  check(go.role === 'host' && come.role === 'guest' && go.room === come.room && /^[A-Z2-9]{6}$/.test(go.room), 'both are sent to one room');
  s.say('Alpha', { t: 'queue', mode: 'duel', rules: 'r' });
  check(s.last('Alpha', 'error')?.code === 'busy', 'a player owes a result before the next match');
  s.say('Alpha', { t: 'report', match, result: 1 });
  s.wait(REPORT_WAIT * 2);
  check(s.rating('Alpha', 'duel') === 100, 'a lone claim waits while the other player is connected');
  s.say('Beta', { t: 'report', match, result: -1 });
  check(s.rating('Alpha', 'duel') === 125 && s.rating('Beta', 'duel') === 100, 'the winner takes the stake and nobody drops below 100');
  s.say('Alpha', { t: 'report', match, result: 1 });
  check(s.rating('Alpha', 'duel') === 125, 'a match counts once');

  match = s.meet('Alpha', 'Beta');
  s.say('Beta', { t: 'report', match, result: 1 });
  s.say('Alpha', { t: 'report', match, result: 1 });
  check(s.last('Alpha', 'void')?.match === match && s.rating('Alpha', 'duel') === 125, 'two winners void the match');

  match = s.meet('Alpha', 'Beta');
  s.leave('Alpha');
  s.say('Beta', { t: 'report', match, result: 1 });
  s.wait(REPORT_WAIT - 1000);
  check(s.rating('Beta', 'duel') === 100, 'a player who dropped has time to come back');
  s.sleep();
  s.wait(1000);
  check(s.rating('Beta', 'duel') === 131, 'and then loses, also when the server slept');
  s.join('Alpha');
  check(s.rating('Alpha', 'duel') === 100, 'the quitter paid');

  match = s.meet('Alpha', 'Beta');
  s.leave('Alpha');
  s.join('Alpha');
  s.say('Alpha', { t: 'report', match, result: 1 });
  s.say('Beta', { t: 'report', match, result: 1 });
  check(s.rating('Beta', 'duel') === 156 && s.last('Alpha', 'account').ratings.duel.losses === 2, 'pulling the plug and claiming a win is a loss');

  match = s.meet('Alpha', 'Beta');
  s.leave('Alpha');
  s.join('Alpha');
  s.wait(BREAK_WINDOW + 1000);
  s.say('Beta', { t: 'report', match, result: 1 });
  s.say('Alpha', { t: 'report', match, result: 1 });
  check(s.last('Alpha', 'void')?.match === match && s.rating('Beta', 'duel') === 156, 'a short break long before does not decide a dispute');

  match = s.meet('Alpha', 'Beta');
  s.wait(MATCH_LIMIT);
  check(s.last('Beta', 'void')?.match === match, 'a match nobody reports is void');
  match = s.meet('Alpha', 'Beta');
  s.say('Alpha', { t: 'report', match, result: 0 });
  s.say('Beta', { t: 'report', match, result: 0 });
  check(s.last('Alpha', 'account').ratings.duel.draws === 1 && s.rating('Beta', 'duel') === 149 && s.rating('Alpha', 'duel') === 107, 'a draw shares the two stakes');
  match = s.meet('Alpha', 'Beta');
  s.say('Alpha', { t: 'report', match, result: 0 });
  s.say('Beta', { t: 'report', match, result: 1 });
  check(s.last('Beta', 'void')?.match === match, 'a draw against a win is void');

  match = s.meet('Alpha', 'Beta');
  s.say('Alpha', { t: 'report', match, result: 2 });
  s.say('Beta', { t: 'report', match, result: 2 });
  check(s.last('Alpha', 'void')?.match === match, 'a match that was not played is void');

  // Void matches are not counted: four of today's count so far.
  match = s.meet('Alpha', 'Beta');
  s.say('Beta', { t: 'report', match, result: -1 });
  check(s.last('Alpha', 'found').match === match, `the ${PAIR_LIMIT}th game of the day is offered`);
  s.meet('Alpha', 'Beta');
  s.wait(ANYBODY * 2);
  check(s.last('Alpha', 'found').match === match, 'and one more is not');
  s.wait(DAY);
  check(s.last('Alpha', 'found').match !== match, 'until the next day');

  s.say('Alpha', { t: 'top', kind: 'duel' });
  const { rows } = s.last('Alpha', 'top');
  check(rows.length === 2 && rows[0][0] === 1 && rows[0][2] >= rows[1][2] && rows[1][0] === 2, 'the table of ratings is in order');
  s.say('Alpha', { t: 'find', kind: 'duel', name: 'bet' });
  check(s.last('Alpha', 'top').rows.length === 1 && s.last('Alpha', 'top').rows[0][1] === 'Beta', 'a player is found by a part of the name');
  s.say('Alpha', { t: 'find', kind: 'duel', name: "%' OR 1" });
  check(s.last('Alpha', 'top').rows.length === 0, 'a strange search finds nobody');
}

// --- Round tables
{
  const s = server();
  const names = ['P0', 'P1', 'P2', 'P3', 'P4', 'P5', 'P6', 'P7'].map((name) => name + 'x');
  for (const name of names) { s.join(name); s.set(name, 'table', 300); }
  for (const name of names.slice(0, 4)) s.say(name, { t: 'queue', mode: 'table', rules: 'r' });
  check(!s.last('P0x', 'table'), 'four players wait a little for eight');
  s.wait(TABLE_WAIT);
  const table = s.last('P0x', 'table');
  check(table?.names.length === 4 && table.pot === 4 * 37 && s.rating('P0x', 'table') === 263, 'then a table of four opens and everybody pays in');
  const pair = (name) => s.last(name, 'bracket').pair;
  const play = (name, result) => { const { match, other } = pair(name); s.say(name, { t: 'report', match, result }); s.say(table.names[other], { t: 'report', match, result: -result }); return table.names[other]; };
  check(names.slice(0, 4).every((name) => pair(name)?.round === 0), 'everybody has a first opponent');
  const loser = play('P0x', 1);
  check(pair(loser) === null && pair('P0x') === null && s.rating('P0x', 'table') === 263 + 37, 'the winner of a first match is paid its share');
  s.say(loser, { t: 'queue', mode: 'duel', rules: 'r' });
  check(s.last(loser, 'queued'), 'who is out may play on elsewhere');
  s.say('P0x', { t: 'queue', mode: 'duel', rules: 'r' });
  check(s.last('P0x', 'error')?.code === 'busy', 'who is still in may not');
  const rest = names.slice(1, 4).filter((name) => name !== loser);
  play(rest[0], 1);
  check(pair('P0x')?.round === 1 && table.names[pair('P0x').other] === rest[0], 'the winners meet');
  play('P0x', 1);
  check(s.last('P0x', 'closed') && s.rating('P0x', 'table') === 263 + 37 + 74, 'the final is worth twice as much');
  const sum = names.slice(0, 4).reduce((total, name) => total + s.rating(name, 'table'), 0);
  check(sum === 1200, 'no points are made or lost at a table');

  s.wait(DAY);
  s.say(loser, { t: 'leave' });
  for (const name of names) s.say(name, { t: 'queue', mode: 'table', rules: 'r' });
  const big = s.last('P7x', 'table');
  check(big?.names.length === 8, 'eight players sit down at once');
  const at = (name) => s.last(name, 'bracket');
  const other = (name) => big.names[at(name).pair.other];
  // The first pairing draws: both are out and their neighbour walks over.
  const start = at('P0x').bracket;
  const seat = (round, slot, side) => big.names[at('P0x').bracket[round][slot][side]];
  const [d1, d2, n1, n2] = [0, 0, 1, 1].map((slot, index) => big.names[start[0][slot][index % 2]]);
  for (const name of [d1, d2]) s.say(name, { t: 'report', match: at(name).pair.match, result: 0 });
  check(at(d1).pair === null && at(d2).pair === null, 'a draw sends both home');
  s.say(n2, { t: 'quit', table: big.table });
  check(at(n1).bracket[1][0][2] === big.names.indexOf(n1), 'leaving loses the match, and a winner without an opponent walks over');
  const [m1, m2, m3, m4] = [2, 2, 3, 3].map((slot, index) => big.names[start[0][slot][index % 2]]);
  s.say(m1, { t: 'report', match: at(m1).pair.match, result: -1 });
  s.leave(m3);
  s.leave(m4);
  s.wait(REPORT_WAIT + 1000);
  check(at(n1).pair && other(n1) === m2, 'a pairing where both are gone holds nobody up');
  s.say(n1, { t: 'report', match: at(n1).pair.match, result: -1 });
  check(s.last(m2, 'closed')?.table === big.table && seat(2, 0, 0) === n1, 'the table ends with its final');

  for (const name of names.slice(0, 4)) { if (!s.ladder.connected(1)) s.join(name); s.join(name); }
  s.wait(DAY);
  const before = names.slice(0, 4).map((name) => { s.say(name, { t: 'queue', mode: 'table', rules: 'r' }); return s.rating(name, 'table'); });
  s.wait(TABLE_WAIT);
  const lost = s.last('P0x', 'table').table;
  for (const name of names.slice(0, 2)) s.say(name, { t: 'abort', table: lost });
  check(!s.last('P0x', 'closed') || s.last('P0x', 'closed').table !== lost, 'half a table cannot call it off');
  s.say(names[2], { t: 'abort', table: lost });
  check(s.last('P0x', 'closed')?.table === lost && names.slice(0, 4).every((name, i) => s.rating(name, 'table') === before[i]), 'a table that never started pays everybody back');
  s.set('P0x', 'table', 100);
  s.wait(DAY);
  for (const name of names.slice(0, 4)) s.say(name, { t: 'queue', mode: 'table', rules: 'r' });
  s.wait(TABLE_WAIT);
  for (const name of names.slice(0, 3)) s.say(name, { t: 'abort', table: s.last('P0x', 'table').table });
  check(s.rating('P0x', 'table') === 100, 'who paid nothing gets nothing back');
  check(s.wait(3 * DAY) === 0 && s.wait(0) === 0, 'with nothing going on the server sleeps');
}

// --- The first game's duels
{
  const s = server();
  for (const name of ['Alpha', 'Beta', 'Gamma']) s.join(name);
  s.say('Alpha', { t: 'queue', mode: 'first_duel', rules: 'r' });
  s.say('Beta', { t: 'queue', mode: 'duel', rules: 'r' });
  s.wait(ANYBODY);
  check(!s.last('Alpha', 'found') && !s.last('Beta', 'found'), 'the two games never meet, whatever their rules say');
  s.say('Beta', { t: 'leave' });
  s.say('Alpha', { t: 'leave' });
  const match = s.meet('Alpha', 'Gamma', 'first_duel');
  s.say('Alpha', { t: 'report', match, result: 1 });
  s.say('Gamma', { t: 'report', match, result: -1 });
  const card = s.last('Alpha', 'account');
  check(s.rating('Alpha', 'first_duel') === 125 && s.rating('Alpha', 'duel') === 100, 'a first game duel moves its own rating');
  check(card.ratings.first_duel.wins === 1 && card.rating === 100, 'and not the overall one of the second game');
  s.say('Alpha', { t: 'top', kind: 'first_duel' });
  check(s.last('Alpha', 'top').rows.length === 2 && s.last('Alpha', 'top').rows[0][1] === 'Alpha', 'it has a table of its own');
  for (let i = 0; i < UNPLAYABLE; i++) {
    const again = s.meet('Alpha', 'Gamma', 'first_duel');
    for (const name of ['Alpha', 'Gamma']) s.say(name, { t: 'report', match: again, result: 2 });
  }
  const before = s.last('Alpha', 'found').match;
  for (const name of ['Alpha', 'Gamma']) s.say(name, { t: 'queue', mode: 'first_duel', rules: 'r' });
  s.wait(ANYBODY);
  check(s.last('Alpha', 'found').match === before, 'two games that cannot play together are not matched for ever');
}

console.log(`ladder check: ${failures.length} failures`);
process.exit(failures.length ? 1 : 0);
