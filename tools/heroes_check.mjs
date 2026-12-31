// Checks the server side of other players' heroes (heroes.js) without a Worker
// runtime:
//
//   node tools/heroes_check.mjs
import { DatabaseSync } from 'node:sqlite';
import { Ladder, LADDER_VERSION } from '../ladder.js';
import { createHash } from 'node:crypto';
import { Heroes, HEROES_VERSION, FLOORS, SEND_GAP, OFFERED, LONGEST, BOARD_DAYS, BOARD_ROWS, DAY_GRACE, cleanAccount, countScore, dayName, dayRoad } from '../heroes.js';

const failures = [];
function check(ok, what) {
  console.log((ok ? 'PASS: ' : 'FAIL: ') + what);
  if (!ok) failures.push(what);
}

const digest = (day) => createHash('sha256').update(dayName(day)).digest();

function server() {
  const db = new DatabaseSync(':memory:');
  const box = { time: 1_800_000_000_000, mail: [] };
  const sql = (query, ...values) => db.prepare(query).all(...values);
  box.ladder = new Ladder({ sql, send: (_conn, message) => box.mail.push(message), now: () => box.time });
  box.heroes = new Heroes({ sql, ladder: box.ladder, now: () => box.time });
  box.ask = (t, more = {}, source = 'here') => box.heroes.answer({ v: HEROES_VERSION, t, ...more }, source, more.board ? digest(more.board) : null);
  box.count = () => sql('SELECT COUNT(*) AS n FROM heroes')[0].n;
  return box;
}

function journey(act, difficulty = 'standard') {
  const log = ['c:relic:amber_seed', 'c:study:none', 'c:folio_keep'];
  for (let chapter = 1; chapter <= act; chapter++) {
    for (let floor = 1; floor <= FLOORS; floor++) log.push(`n:${chapter}-${floor}-1`, 'w:7:0', 'c:skip');
  }
  log.pop();
  return { preset: 'campaign-blue', seed: 5, difficulty, log };
}

// --- What counts as the account of a journey
check([1, 2, 3].every((act) => cleanAccount(act, journey(act))), 'a journey to each act passes');
check(!cleanAccount(2, journey(1)) && !cleanAccount(1, journey(2)), 'an account ends at its own act');
for (const [what, change] of [
  ['a skipped floor', (told) => told.log.splice(told.log.indexOf('n:1-4-1'), 1)],
  ['floors out of order', (told) => { told.log[told.log.indexOf('n:1-2-1')] = 'n:1-3-1'; }],
  ['a guardian not beaten', (told) => told.log.pop()],
  ['a step of another kind', (told) => told.log.splice(1, 0, 'x:1')],
  ['markup', (told) => told.log.splice(1, 0, 'c:<b>')],
  ['too many steps', (told) => told.log.unshift(...Array(LONGEST).fill('c:skip'))],
  ['an unknown difficulty', (told) => { told.difficulty = 'easy'; }],
  ['a broken seed', (told) => { told.seed = -1; }],
  ['a log that is no list', (told) => { told.log = 'n:1-1-1'; }],
  ['a returning enemy that is no record', (told) => { told.nemesis = []; }],
]) {
  const told = journey(1);
  change(told);
  check(!cleanAccount(1, told), `${what} is refused`);
}
check(!('extra' in cleanAccount(1, { ...journey(1), extra: 'x'.repeat(5000) })), 'nothing else is stored');

{
  const s = server();
  s.ask('name', { key: 'a', name: 'Anna' });
  const told = journey(1);
  const fall = { key: 'a', act: 1, rules: 17, told };
  check(s.ask('fall', fall).error === 'hero', 'a victory cannot be reported as a loss');
  told.log = told.log.slice(0, 4);
  check(s.ask('fall', fall).ok, 'a first-floor defeat is shared');
  const ask = { rules: 17, trial: 0, fallen: true };
  check(s.ask('meet', { ...ask, key: 'a' }).losses.length === 0, 'own losses stay local');
  const { losses, heroes } = s.ask('meet', ask);
  check(!heroes.length && losses.length === 1 && losses[0].name === 'Anna' && losses[0].act === 1, 'a different player sees the fallen hero separately');
  check(!s.ask('meet', { ...ask, seen: ['f' + losses[0].id] }).losses.length, 'a claimed body is skipped');
}

// --- Sending and meeting
{
  const s = server();
  check(s.ask('who', { key: 'a' }).name === '' && s.ask('send', { key: 'a', act: 1, rules: 17, told: journey(1) }).error === 'account', 'nobody sends a hero without a nickname');
  check(s.ask('name', { key: 'a', name: 'x' }).error === 'name' && s.ask('name', { key: 'a', name: 'Anna' }).name === 'Anna' && s.ask('who', { key: 'a' }).name === 'Anna', 'a nickname is made');
  check(s.ask('name', { key: 'b', name: 'ANNA' }).error === 'taken', 'and is taken for others');
  s.ask('name', { key: 'b', name: 'Boris' }, 'there');
  check(s.ask('name', { key: 'a', name: 'Anna' }).name === 'Anna' && s.ask('name', { key: 'a', name: 'Other' }).name === 'Anna', 'a key keeps its one nickname');
  check(s.ask('send', { key: 'a', act: 1, rules: 17, told: journey(1) }).ok, 'a hero is stored');
  check(s.ask('send', { key: 'a', act: 2, rules: 17, told: journey(2) }).error === 'wait', 'the next one has to wait');
  s.time += SEND_GAP;
  check(s.ask('send', { key: 'a', act: 1, rules: 17, told: journey(1, 'trial_3') }).ok && s.count() === 1, 'the latest of an act replaces the one before');
  check(s.ask('meet', { key: 'a', rules: 17, trial: 0 }).heroes.length === 0, 'nobody meets their own hero');
  const [met] = s.ask('meet', { key: 'b', rules: 17, trial: 0 }).heroes;
  check(met.name === 'Anna' && met.act === 1 && met.told.difficulty === 'trial_3' && s.ask('meet', { rules: 17, trial: 0 }).heroes.length === 1, 'others meet it under its name, with or without a nickname');
  check(s.ask('meet', { key: 'b', rules: 18, trial: 0 }).heroes.length === 0, 'heroes of other rules are kept apart');
  check(s.ask('meet', { key: 'b', rules: 17, trial: 0, seen: [met.id] }).heroes.length === 1, 'one already met comes again while there is nobody else');
  for (let i = 0; i < 6; i++) {
    s.ask('name', { key: 'k' + i, name: 'Player ' + i }, 'place ' + i);
    s.ask('send', { key: 'k' + i, act: 1, rules: 17, told: journey(1, i < 3 ? 'trial_1' : 'trial_6') });
  }
  const near = s.ask('meet', { key: 'b', rules: 17, trial: 1 }).heroes;
  check(near.length === OFFERED && near.every((hero) => hero.told.difficulty === 'trial_1'), 'the nearest difficulty comes first');
  const known = s.ask('meet', { key: 'b', rules: 17, trial: 1, seen: near.map((hero) => 'p' + hero.id) }).heroes;
  check(known.length === OFFERED && known.every((hero) => !near.some((other) => other.id === hero.id)), 'new heroes come before those already met');
  // Deleting the nickname in the rated games deletes the heroes too.
  s.ladder.open('line', { source: '' });
  s.ladder.message('line', { t: 'hello', v: LADDER_VERSION, key: 'a' });
  const before = s.count();
  s.ladder.message('line', { t: 'forget' });
  check(s.count() === before - 1 && s.ask('who', { key: 'a' }).name === '', 'a deleted nickname takes its heroes along');
  for (const bad of [null, 5, [], {}, { v: 1 }, { v: 9, t: 'who' }]) check(Boolean(s.heroes.answer(bad).error), `nonsense is refused: ${JSON.stringify(bad)}`);
  for (const bad of [{}, { rules: 17 }, { rules: '17', trial: 0 }, { rules: 17, trial: 9 }]) check(s.ask('meet', bad).error === 'request', `a broken question is refused: ${JSON.stringify(bad)}`);
  check(s.ask('send', { key: 'b', act: 'x', rules: 17, told: journey(1) }).error === 'hero' && s.ask('send', { key: 'b', act: 1, rules: 17, told: null }).error === 'hero', 'a broken hero is refused');
}

// --- Scores
{
  const s = server();
  const DAY = 24 * 3600 * 1000;
  const today = new Date(s.time).toISOString().slice(0, 10);
  const daily = (act, day = today) => { const road = dayRoad(digest(day)); return { ...journey(act, road.difficulty), seed: road.seed }; };
  const one = countScore(journey(1).log, 0);
  // Seven rooms left, eight duels of seven rounds, the first guardian.
  check(one.score === 7 * 10 + 8 * (40 + 8 * 2) + 150 && one.act === 1 && one.floor === 8 && !one.won, 'a first act is counted: ' + JSON.stringify(one));
  const whole = countScore(journey(3).log, 0);
  check(whole.won && !whole.beyond && whole.score === 23 * 10 + 24 * 56 + 150 * 6 + 500, 'a whole road is counted: ' + whole.score);
  check(countScore(journey(3).log, 5).score === whole.score * 2, 'five trials double the points');
  const portal = [...journey(3).log, 'c:portal_enter', 'n:4-1-1', 'c:heal', 'n:4-2-1', 'w:5:0', 'c:skip', 'n:4-3-1', 'w:9:0'];
  check(countScore(portal, 0).beyond && countScore(portal, 0).act === 4, 'the road beyond the Portal is counted');
  for (const [what, log] of [['a second win in a room', ['n:1-1-1', 'w:3:0', 'w:3:0']], ['a win before the first room', ['w:3:0']], ['a gate passed without its guardian', journey(2).log.filter((step, index, all) => !(step.startsWith('w:') && all[index - 1] === 'n:1-8-1'))], ['a road from its middle', ['n:2-1-1']], ['rooms after the last', [...portal, 'n:5-1-1']]]) check(countScore(log, 0) === null, what + ' is refused');
  check(s.ask('score', { key: 'a', rules: 18, told: journey(1) }).error === 'account', 'a result needs a nickname');
  s.ask('name', { key: 'a', name: 'Anna' });
  s.ask('name', { key: 'b', name: 'Boris' }, 'there');
  check(s.ask('board', { board: today }).rows.length === 0, 'an empty board is empty');
  let told = s.ask('score', { key: 'a', board: today, rules: 18, told: daily(1) });
  check(told.ok && told.place === 1, 'a result of the day is entered: ' + JSON.stringify(told));
  const lost = daily(1);
  lost.log = lost.log.slice(0, 4);
  check(s.ask('score', { key: 'a', board: today, rules: 18, told: lost }).ok && s.ask('board', { board: today }).rows[0].score === told.score, 'a worse one does not replace it');
  check(s.ask('score', { key: 'b', board: today, rules: 18, told: daily(3) }).place === 1, 'a better player comes first');
  const { rows, total, own } = s.ask('board', { key: 'a', board: today });
  check(total === 2 && rows[0].name === 'Boris' && rows[0].won && !rows[0].you && rows[1].you && own.place === 2 && !('told' in rows[0]) && !('account' in rows[0]), 'the board has names, results and the own place');
  check(s.ask('board', {}).rows.length === 0 && s.ask('score', { key: 'a', rules: 18, told: journey(2) }).ok && s.ask('board', {}).rows.length === 1, 'ordinary roads have a board of their own');
  for (const [what, change] of [['another seed', (t) => { t.seed += 1; }], ['another level', (t) => { t.difficulty = 'trial_6'; }], ['no steps', (t) => { t.log = []; }], ['markup', (t) => { t.preset = '<b>'; }], ['a step of another kind', (t) => { t.log.push('x:1'); }]]) {
    const bad = daily(1);
    change(bad);
    check(s.ask('score', { key: 'a', board: today, rules: 18, told: bad }).error === 'score', what + ' is refused');
  }
  const tomorrow = new Date(s.time + DAY).toISOString().slice(0, 10);
  check(s.ask('score', { key: 'a', board: tomorrow, rules: 18, told: daily(1, tomorrow) }).error === 'score' && s.ask('score', { key: 'a', board: '2027-02-31', rules: 18, told: daily(1) }).error === 'score', 'neither tomorrow nor a day that is none takes results');
  s.time = Date.parse(today + 'T00:00:00Z') + DAY + DAY_GRACE - 1;
  check(s.ask('score', { key: 'a', board: today, rules: 18, told: daily(2) }).ok, 'a road ended after midnight still counts');
  s.time += 1;
  check(s.ask('score', { key: 'a', board: today, rules: 18, told: daily(3) }).error === 'late', 'a day long past takes nothing more');
  for (let i = 0; i < BOARD_ROWS + 3; i++) {
    s.ask('name', { key: 'k' + i, name: 'Player ' + i }, 'place ' + i);
    s.ask('score', { key: 'k' + i, rules: 18, told: journey(3) });
  }
  const long = s.ask('board', { key: 'a' });
  check(long.rows.length === BOARD_ROWS && long.total === BOARD_ROWS + 4 && long.own.place === BOARD_ROWS + 4 && long.rows[0].name === 'Player 0', 'a long board is cut, the own place still told, the earlier of equals first');
  s.time += BOARD_DAYS * DAY;
  const then = new Date(s.time).toISOString().slice(0, 10);
  s.ask('score', { key: 'a', board: then, rules: 18, told: daily(1, then) });
  check(s.ask('board', { board: today }).total === 0 && s.ask('board', {}).total === BOARD_ROWS + 4, 'old days are cleared away, ordinary roads stay');
  s.ladder.open('line', { source: '' });
  s.ladder.message('line', { t: 'hello', v: LADDER_VERSION, key: 'a' });
  s.ladder.message('line', { t: 'forget' });
  check(s.ask('board', { board: then }).total === 0 && s.ask('board', {}).total === BOARD_ROWS + 3, 'a deleted nickname takes its results along');
  check(s.ask('board', { board: 'x' }).error === 'request', 'a board that is none is refused');
}

console.log(`HEROES: ${failures.length} failure(s)`);
process.exit(failures.length ? 1 : 0);
