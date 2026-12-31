// Serves the exported Web build from the static asset store.
//
// Assets above Cloudflare's 25 MiB limit are stored as sequential .part0,
// .part1, ... files and listed in parts.json with their total size. This
// streams them back together under the original name with a Content-Length,
// so the loading bar can show progress, and a missing part fails instead of
// ending in a short file. The parts are stored uncompressed: Cloudflare
// negotiates its own Content-Encoding and strips one set here.
//
// The game reads your own game files through SharedArrayBuffer, which needs a
// cross-origin isolated page, so every response gets the isolation headers.
import { DurableObject } from 'cloudflare:workers';
import parts from './parts.json';
import { admit, newBudget } from './relay_limits.js';
import { Ladder } from './ladder.js';
import { Heroes, MAX_BODY, dayName } from './heroes.js';

// Online play relay: /relay?room=CODE&role=host|guest lets players meet
// without opening ports. One Durable Object per room passes binary frames
// between the host (peer 1) and its guests (peers 2 and up). Each frame
// starts with a little-endian u32 peer id: the target when sent, replaced by
// the sender's id when delivered. Guests may only reach the host; the host
// reaches one guest, or all of them with id 0. Text frames are control
// messages: welcome/join/leave from the relay, refuse/kick from the host.
// Every connection may send frames up to one game frame in size, within a
// budget of frames and bytes per second (relay_limits.js); beyond that it
// is closed.
//
// A quiet connection is ended somewhere on the way after a minute or two, so
// the games send the text "ping" now and then; it is answered with "pong"
// without waking the room. A line can also die without a word. A player who
// comes back with the same `seat` (a secret of their own, made anew for every
// room) takes the place of their dead connection at once.
const ROOM_CODE = /^[A-Z2-9]{6}$/;
const RELAY_VERSION = '1';
const MAX_GUESTS = 8;
const SEAT = /^[0-9a-f]{32}$/;
const REPLACED = 4002;

export class RelayRoom extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    // Per-connection send budgets; they start full again after the room
    // wakes from hibernation.
    this.budgets = new Map();
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
  }

  async fetch(request) {
    const url = new URL(request.url);
    const role = url.searchParams.get('role');
    const seat = SEAT.test(url.searchParams.get('seat') || '') ? url.searchParams.get('seat') : '';
    let host = this._peer(1);
    let id;
    if (role === 'host') {
      if (host && !this._sits(host, seat)) return this._refuse(role, 409, 'This room is already hosted.');
      if (host) this._replace(host);
      const max = Number(url.searchParams.get('max') || '1');
      await this.ctx.storage.put({ max: Math.max(1, Math.min(MAX_GUESTS, Math.floor(max) || 1)), refuse: false, next: 2 });
      id = 1;
    } else {
      if (!host) return this._refuse(role, 404, 'No game is hosted in this room.');
      const settings = await this.ctx.storage.get(['max', 'refuse', 'next']);
      const before = this._guests().find((ws) => this._sits(ws, seat));
      if (before) this._replace(before);
      if (settings.get('refuse') || this._guests().length >= (settings.get('max') || 1)) return this._refuse(role, 403, 'This room is full.');
      id = settings.get('next') || 2;
      await this.ctx.storage.put('next', id + 1);
      // The host may have left while the room was looked up.
      host = this._peer(1);
      if (!host) return this._refuse(role, 404, 'No game is hosted in this room.');
    }
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ id, seat, since: Date.now() });
    this._send(server, JSON.stringify({ t: 'welcome', id }));
    if (id !== 1) this._send(host, JSON.stringify({ t: 'join', id }));
    this._log('open', { id });
    return new Response(null, { status: 101, webSocket: client });
  }

  // One line for the Worker's logs. A room is told apart by a piece of its
  // object's id; codes, names and addresses stay out.
  _log(what, more) {
    console.log(JSON.stringify({ relay: what, room: this.ctx.id.toString().slice(0, 10), ...more }));
  }

  _refuse(role, status, reason) {
    this._log('refused', { role, status });
    return new Response(reason, { status });
  }

  _peer(id) {
    return this.ctx.getWebSockets().find((ws) => ws.deserializeAttachment()?.id === id);
  }

  _guests() {
    return this.ctx.getWebSockets().filter((ws) => ws.deserializeAttachment()?.id > 1);
  }

  _sits(ws, seat) {
    return Boolean(seat) && ws.deserializeAttachment()?.seat === seat;
  }

  _send(ws, message) {
    try { ws?.send(message); } catch { /* it is closing: its end is told by webSocketClose */ }
  }

  _close(ws, code, reason) {
    try { ws.close(code, reason); } catch { /* it is closed */ }
  }

  // The same player is here again: their connection before has died unnoticed.
  _replace(ws) {
    this._log('replaced', this._facts(ws));
    this._left(ws);
    this._close(ws, REPLACED, 'Replaced by a new connection.');
  }

  _facts(ws) {
    const { id = 0, since = 0 } = ws.deserializeAttachment() ?? {};
    return { id, seconds: since ? Math.round((Date.now() - since) / 1000) : -1 };
  }

  async webSocketMessage(ws, message) {
    const from = ws.deserializeAttachment()?.id;
    if (!from) return;
    const text = typeof message === 'string';
    let budget = this.budgets.get(ws);
    if (!budget) {
      budget = newBudget(Date.now());
      this.budgets.set(ws, budget);
    }
    const refused = admit(budget, text ? message.length : message.byteLength ?? 0, text, Date.now());
    if (refused) {
      this._log('cut off', { ...this._facts(ws), ...refused });
      this._close(ws, refused.code, refused.reason);
      this._left(ws);
      return;
    }
    if (text) {
      if (from !== 1) return;
      let control;
      try { control = JSON.parse(message); } catch { return; }
      if (control?.t === 'refuse') await this.ctx.storage.put('refuse', Boolean(control.on));
      else if (control?.t === 'kick' && Number.isInteger(control.id) && control.id > 1) {
        const guest = this._peer(control.id);
        if (guest) this._close(guest, 4000, 'Removed by the host.');
      }
      return;
    }
    if (!(message instanceof ArrayBuffer) || message.byteLength < 6) return;
    const view = new DataView(message);
    const target = view.getUint32(0, true);
    view.setUint32(0, from, true);
    if (from !== 1) {
      if (target === 1) this._send(this._peer(1), message);
    } else if (target === 0) {
      for (const peer of this._guests()) this._send(peer, message);
    } else {
      this._send(this._peer(target), message);
    }
  }

  async webSocketClose(ws, code, reason, clean) {
    if (ws.deserializeAttachment()?.id) this._log('closed', { ...this._facts(ws), code, clean });
    this._left(ws);
  }

  async webSocketError(ws, error) {
    if (ws.deserializeAttachment()?.id) this._log('failed', { ...this._facts(ws), error: String(error?.message ?? error).slice(0, 200) });
    this._left(ws);
  }

  _left(ws) {
    this.budgets.delete(ws);
    const id = ws.deserializeAttachment()?.id;
    if (!id) return;
    ws.serializeAttachment({ id: 0 });
    if (id !== 1) return this._send(this._peer(1), JSON.stringify({ t: 'leave', id }));
    // Nobody holds a seat of a room without its host.
    for (const guest of this._guests()) {
      guest.serializeAttachment({ id: 0 });
      this.budgets.delete(guest);
      this._close(guest, 4001, 'The host left.');
    }
  }
}

// Rated games: /ladder is one WebSocket per player to the single LadderRoom,
// which holds the accounts and ratings and finds opponents (ladder.js has the
// rules). It speaks short JSON text messages. The games themselves are played
// through relay rooms. A player's key comes in a message, never in the
// address, and only its hash is kept.
const LADDER_MESSAGE = 1024;
const LADDER_RATE = { burst: 40, second: 4 };
const LADDER_PLAYERS = 2000;
// Heroes of the Expedition: /heroes answers one small JSON request at a time
// from the same room, as they belong to the same accounts (heroes.js).
const HEROES_RATE = { burst: 30, second: 0.5 };

async function hash(value) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

export class LadderRoom extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.budgets = new Map();
    this.visitors = new Map();
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair('ping', 'pong'));
    this.ladder = new Ladder({
      // Tests make many names: wrangler dev --var LADDER_NAMES:1000
      names: Number(env.LADDER_NAMES) || undefined,
      sql: (query, ...values) => ctx.storage.sql.exec(query, ...values).toArray(),
      send: (ws, message) => { try { ws.send(JSON.stringify(message)); } catch { /* it is closing */ } },
      save: (ws, state) => { try { ws.serializeAttachment(state); } catch { /* it is closed */ } },
    });
    this.heroes = new Heroes({ sql: this.ladder.sql, ladder: this.ladder });
    for (const ws of ctx.getWebSockets()) {
      if (ws.readyState === WebSocket.OPEN) this.ladder.open(ws, ws.deserializeAttachment() ?? {});
    }
  }

  async fetch(request) {
    const heroes = new URL(request.url).pathname === '/heroes';
    if (!heroes && this.ctx.getWebSockets().length >= LADDER_PLAYERS) return new Response('The server is full.', { status: 503 });
    // Where names are made from is only kept as a salted hash, for a day.
    let salt = await this.ctx.storage.get('salt');
    if (!salt) {
      salt = crypto.randomUUID();
      await this.ctx.storage.put('salt', salt);
    }
    const address = request.headers.get('CF-Connecting-IP') || '';
    const source = address ? await hash(salt + address) : '';
    if (heroes) return this.meetHeroes(request, source);
    const [client, server] = Object.values(new WebSocketPair());
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ source });
    this.ladder.open(server, { source });
    return new Response(null, { status: 101, webSocket: client });
  }

  async meetHeroes(request, source) {
    const now = Date.now();
    const refill = (budget) => Math.min(HEROES_RATE.burst, budget.left + ((now - budget.at) / 1000) * HEROES_RATE.second);
    if (this.visitors.size > 1000) for (const [who, budget] of this.visitors) if (refill(budget) >= HEROES_RATE.burst) this.visitors.delete(who);
    const left = refill(this.visitors.get(source) ?? { left: HEROES_RATE.burst, at: now }) - 1;
    this.visitors.set(source, { left: Math.max(0, left), at: now });
    if (left < 0) return json({ error: 'wait' }, 429);
    const body = await request.text();
    if (body.length > MAX_BODY) return json({ error: 'request' }, 413);
    let packet;
    try { packet = JSON.parse(body); } catch { return json({ error: 'request' }, 400); }
    if (!packet || typeof packet !== 'object') return json({ error: 'request' }, 400);
    if ('key' in packet) packet.key = typeof packet.key === 'string' && /^[0-9a-f]{64}$/.test(packet.key) ? await hash(packet.key) : '';
    const day = packet.t === 'score' && typeof packet.board === 'string' && packet.board.length === 10 ? packet.board : '';
    const digest = day ? new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(dayName(day)))) : null;
    return json(this.heroes.answer(packet, source, digest));
  }

  async webSocketMessage(ws, message) {
    const now = Date.now();
    const budget = this.budgets.get(ws) ?? { left: LADDER_RATE.burst, at: now };
    budget.left = Math.min(LADDER_RATE.burst, budget.left + ((now - budget.at) / 1000) * LADDER_RATE.second) - 1;
    budget.at = now;
    this.budgets.set(ws, budget);
    if (budget.left < 0 || typeof message !== 'string' || message.length > LADDER_MESSAGE) {
      ws.close(1008, 'Too many messages.');
      return this.webSocketClose(ws);
    }
    let packet;
    try { packet = JSON.parse(message); } catch { return; }
    if (!packet || typeof packet !== 'object') return;
    if ('key' in packet) packet.key = typeof packet.key === 'string' && /^[0-9a-f]{64}$/.test(packet.key) ? await hash(packet.key) : '';
    this.ladder.message(ws, packet);
    await this.wake();
  }

  async webSocketClose(ws) {
    this.budgets.delete(ws);
    this.ladder.gone(ws);
    await this.wake();
  }

  async webSocketError(ws) {
    await this.webSocketClose(ws);
  }

  async alarm() {
    const next = this.ladder.tick();
    if (next) await this.ctx.storage.setAlarm(next);
  }

  // Sees to it that the clock runs while anybody waits or plays.
  async wake() {
    const wait = this.ladder.pending();
    if (!wait) return;
    const at = await this.ctx.storage.getAlarm();
    if (at === null || at > Date.now() + wait) await this.ctx.storage.setAlarm(Date.now() + wait);
  }
}

const CONTENT_TYPES = {
  wasm: 'application/wasm',
  js: 'text/javascript; charset=utf-8',
  json: 'application/json; charset=utf-8',
  pck: 'application/octet-stream',
};

const WIKI_POLICY = "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";

const SITE = 'https://demiurges.wwworm.com';
const SEARCH_CONSOLE = 'google99442065777977ba';
const ROBOTS = `User-agent: *
Allow: /

Sitemap: ${SITE}/wiki/sitemap.xml
`;

function text(body, type = 'text/plain; charset=utf-8') {
  const headers = isolate(new Headers({ 'Content-Type': type, 'Cache-Control': 'no-cache' }));
  return new Response(body, { headers });
}

function json(value, status = 200) {
  const headers = isolate(new Headers({ 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' }));
  return new Response(JSON.stringify(value), { status, headers });
}

// Where /wiki/ sends a reader: the page and language of a first-style address
// (?lang=<lang>&page=<page>, including the pages that later moved), otherwise
// the contents in the browser's language.
function wikiAddress(url, request) {
  let lang = url.searchParams.get('lang');
  if (lang !== 'en' && lang !== 'ru') {
    lang = /^\s*ru\b/i.test(request.headers.get('Accept-Language') || '') ? 'ru' : 'en';
  }
  let page = url.searchParams.get('page') || '';
  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(page) || page === 'home') page = '';
  const old = page === 'all-spells' ? 'spells' : /^el[12]-(.+)$/.exec(page)?.[1];
  if (old) {
    page = old === 'spells' ? 'spells'
      : ['creatures', 'artifacts', 'skills', 'specializations'].includes(old) ? 'all-' + old
      : /^(skill|spec)-/.test(old) ? old : 'card-' + old;
  }
  return `${url.origin}/wiki/${lang}/${page}${url.hash}`;
}

function isolate(headers) {
  headers.set('Cross-Origin-Opener-Policy', 'same-origin');
  headers.set('Cross-Origin-Embedder-Policy', 'require-corp');
  headers.set('Cross-Origin-Resource-Policy', 'same-origin');
  headers.set('X-Content-Type-Options', 'nosniff');
  return headers;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/relay') {
      const room = (url.searchParams.get('room') || '').toUpperCase();
      const role = url.searchParams.get('role');
      if (request.headers.get('Upgrade') !== 'websocket') return new Response('Expected a WebSocket.', { status: 426 });
      if (!ROOM_CODE.test(room) || (role !== 'host' && role !== 'guest') || url.searchParams.get('v') !== RELAY_VERSION) {
        return new Response('Invalid room.', { status: 400 });
      }
      return env.RELAY.get(env.RELAY.idFromName(room)).fetch(request);
    }
    if (url.pathname === '/ladder') {
      if (request.headers.get('Upgrade') !== 'websocket') return new Response('Expected a WebSocket.', { status: 426 });
      return env.LADDER.get(env.LADDER.idFromName('main')).fetch(request);
    }
    if (url.pathname === '/heroes') {
      if (request.method !== 'POST') return new Response('Method not allowed', { status: 405 });
      if (Number(request.headers.get('Content-Length') || 0) > MAX_BODY) return json({ error: 'request' }, 413);
      return env.LADDER.get(env.LADDER.idFromName('main')).fetch(request);
    }
    if (url.protocol === 'http:' && url.hostname !== 'localhost' && url.hostname !== '127.0.0.1') {
      url.protocol = 'https:';
      return Response.redirect(url.href, 308);
    }
    if (url.pathname === '/robots.txt') return text(ROBOTS);
    // Google Search Console's proof that this site is the owner's.
    if (url.pathname === `/${SEARCH_CONSOLE}.html`) return text(`google-site-verification: ${SEARCH_CONSOLE}.html`, 'text/html; charset=utf-8');
    // The wiki (public/wiki, built by tools/build_wiki.py) is a static site of
    // its own: it never needs the engine and allows nothing but its own files.
    // Its pages are /wiki/<lang>/<page>; /wiki/ picks the reader's language,
    // and the first addresses, /wiki/?lang=<lang>&page=<page>, move for good.
    if (url.pathname === '/wiki' || url.pathname === '/wiki/' || url.pathname === '/wiki/index.html') {
      return Response.redirect(wikiAddress(url, request), url.searchParams.has('page') || url.searchParams.has('lang') ? 301 : 302);
    }
    const entry = parts[url.pathname];
    if (!entry) {
      let response = await env.ASSETS.fetch(request);
      // An unknown wiki page shows the contents (wiki.js says the page does
      // not exist), answered as a 404 so search engines drop it.
      const language = /^\/wiki\/(en|ru)\//.exec(url.pathname)?.[1];
      const missing = response.status === 404 && Boolean(language);
      if (missing) response = await env.ASSETS.fetch(new URL(`/wiki/${language}/`, url.origin));
      const headers = isolate(new Headers(response.headers));
      if (url.pathname.startsWith('/wiki/')) {
        headers.set('Cache-Control', 'no-cache');
        headers.set('Content-Security-Policy', WIKI_POLICY);
      }
      if (missing) return new Response(response.body, { status: 404, headers });
      return new Response(response.body, {
        status: response.status,
        statusText: response.statusText,
        headers,
      });
    }
    const headers = isolate(new Headers());
    headers.set('Content-Type', CONTENT_TYPES[url.pathname.split('.').pop().toLowerCase()] || 'application/octet-stream');
    headers.set('Content-Length', String(entry.size));
    // index.wasm keeps its name across exports; the service worker's install
    // must not pick up a stale copy from the HTTP cache.
    headers.set('Cache-Control', 'no-cache');
    if (request.method === 'HEAD') return new Response(null, { headers });
    if (request.method !== 'GET') return new Response('Method not allowed', { status: 405, headers });
    let index = 0;
    let reader = null;
    const body = new ReadableStream({
      async pull(controller) {
        try {
          while (true) {
            if (!reader) {
              if (index === entry.count) {
                controller.close();
                return;
              }
              const response = await env.ASSETS.fetch(new URL(`${url.pathname}.part${index++}`, url.origin));
              if (!response.ok) throw new Error('Incomplete engine export');
              reader = response.body.getReader();
            }
            const chunk = await reader.read();
            if (!chunk.done) {
              controller.enqueue(chunk.value);
              return;
            }
            reader.releaseLock();
            reader = null;
          }
        } catch (error) {
          controller.error(error);
        }
      },
      async cancel() {
        if (reader) await reader.cancel();
      },
    });
    return new Response(body, { headers });
  },
};
