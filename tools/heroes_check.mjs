// Checks the server side of other players' heroes (heroes.js) without a Worker
// runtime:
//
//   node tools/heroes_check.mjs
import { DatabaseSync } from 'node:sqlite';
import { Ladder, LADDER_VERSION } from '../ladder.js';
import { Heroes, HEROES_VERSION, FLOORS, SEND_GAP, OFFERED, LONGEST, cleanAccount } from '../heroes.js';

const failures = [];
function check(ok, what) {
  console.log((ok ? 'PASS: ' : 'FAIL: ') + what);
  if (!ok) failures.push(what);
}

function server() {
  const db = new DatabaseSync(':memory:');
  const box = { time: 1_800_000_000_000, mail: [] };
  const sql = (query, ...values) => db.prepare(query).all(...values);
  box.ladder = new Ladder({ sql, send: (_conn, message) => box.mail.push(message), now: () => box.time });
  box.heroes = new Heroes({ sql, ladder: box.ladder, now: () => box.time });
  box.ask = (t, more = {}, source = 'here') => box.heroes.answer({ v: HEROES_VERSION, t, ...more }, source);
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
  check(s.ask('meet', { key: 'b', rules: 17, trial: 0, seen: [met.id] }).heroes.length === 0, 'one already met does not come again');
  for (let i = 0; i < 6; i++) {
    s.ask('name', { key: 'k' + i, name: 'Player ' + i }, 'place ' + i);
    s.ask('send', { key: 'k' + i, act: 1, rules: 17, told: journey(1, i < 3 ? 'trial_1' : 'trial_6') });
  }
  const near = s.ask('meet', { key: 'b', rules: 17, trial: 1 }).heroes;
  check(near.length === OFFERED && near.every((hero) => hero.told.difficulty === 'trial_1'), 'the nearest difficulty comes first');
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

console.log(`HEROES: ${failures.length} failure(s)`);
process.exit(failures.length ? 1 : 0);
