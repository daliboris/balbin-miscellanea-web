// Check the prefetch of the previous / next register entry together with the page cache: a
// headless Edge/Chrome opens an entry page, waits while the browser prefetches the neighbours
// (<link rel="prefetch"> of the block toolbar, templates/balbin-blocks.html), then follows the
// link "Další" and reports the requests of the entry pages over the DevTools protocol.
// Passes when the page has prefetch links, the browser requested each of them as a prefetch
// and the next entry came from the page cache of the server (X-Page-Cache: hit,
// modules/page-cache.xql).
//
// Called by scripts/test-prefetch.ps1 and scripts/test-prefetch.sh (help and defaults there);
// needs Node 22+ (global fetch and WebSocket) and Edge or Chrome.
//
// The browser is logged in as a reader (login.mjs): the pages may be read only by the group
// tei. --user/--password is the DBA that empties the page cache.
//
// Options: --entry <path in the app>  --port <n>  --browser <exe>  --wait <s>
//          --clear <true|false>  --user <name>  --password <password>
//          --reader <user in group tei>  --reader-password <password>
// Exit codes: 0 check passed, 1 check failed or error (browser, server), 2 bad arguments.
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { login, setBrowserCookies } from './login.mjs';

const APP = 'balbin-miscellanea';
const CACHE = 'balbin-miscellanea-pages';

function fail(message, code = 1) {
    console.error(`test-prefetch: ${message}`);
    process.exit(code);
}

const opts = { entry: 'people/wikidata-Q868', port: '8091', browser: null, wait: '6',
    clear: 'true', user: 'admin', password: '', reader: 'tei', 'reader-password': 'simple' };
const args = process.argv.slice(2);
for (let i = 0; i < args.length; i++) {
    const key = args[i].replace(/^--/, '');
    if (!(key in opts) || i + 1 >= args.length) {
        fail(`unknown option or missing value: ${args[i]}`, 2);
    }
    opts[key] = args[++i];
}
const waitMs = Number(opts.wait) * 1000;
if (!(waitMs >= 0)) {
    fail(`--wait must be a number of seconds: ${opts.wait}`, 2);
}
if (!['true', 'false'].includes(opts.clear)) {
    fail(`--clear must be true or false: ${opts.clear}`, 2);
}

const server = `http://localhost:${opts.port}/exist`;
const base = `${server}/apps/${APP}`;
const entryUrl = `${base}/${opts.entry.replace(/^\/+/, '')}`;

function findBrowser() {
    const candidates = [
        opts.browser,
        process.env.BROWSER,
        'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
        'C:/Program Files/Microsoft/Edge/Application/msedge.exe',
        'C:/Program Files/Google/Chrome/Application/chrome.exe',
        '/usr/bin/microsoft-edge',
        '/usr/bin/google-chrome',
        '/usr/bin/chromium',
        '/usr/bin/chromium-browser',
    ];
    return candidates.find((c) => c && existsSync(c));
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// empty the page cache, so that the entry and its neighbours are rendered anew (as admin via REST)
async function clearCache() {
    const query = `<query xmlns="http://exist.sourceforge.net/NS/exist"><text><![CDATA[
        if (cache:names() = "${CACHE}") then cache:clear("${CACHE}") else () ]]></text></query>`;
    const auth = Buffer.from(`${opts.user}:${opts.password}`).toString('base64');
    let response;
    try {
        response = await fetch(`${server}/rest/db`, { method: 'POST', body: query,
            headers: { 'Content-Type': 'application/xml', Authorization: `Basic ${auth}` } });
    } catch (e) {
        fail(`server ${server} not reachable: ${e.message}`);
    }
    if (!response.ok) {
        fail(`clearing the page cache failed: HTTP ${response.status} (user ${opts.user})`);
    }
}

try {
    await fetch(`${base}/api/version`);
} catch (e) {
    fail(`server ${server} not reachable: ${e.cause?.code ?? e.message}`);
}
if (opts.clear === 'true') {
    await clearCache();
}
let cookies;
try {
    cookies = await login(base, opts.reader, opts['reader-password']);
} catch (e) {
    fail(e.message);
}

const browserPath = findBrowser();
if (!browserPath) {
    fail('Edge or Chrome not found; give --browser or BROWSER');
}
const port = 9300 + Math.floor(Math.random() * 600);
const profile = mkdtempSync(join(tmpdir(), 'test-prefetch-'));
const browser = spawn(browserPath, ['--headless=new', `--remote-debugging-port=${port}`,
    `--user-data-dir=${profile}`, '--no-first-run', '--no-default-browser-check', 'about:blank'],
    { stdio: 'ignore' });

let exitCode = 1;
let ws;
try {
    let targets;
    for (let i = 0; i < 100 && !targets; i++) {
        try {
            targets = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
        } catch {
            await sleep(200);
        }
    }
    if (!targets) {
        throw new Error(`browser did not start: ${browserPath}`);
    }
    ws = new WebSocket(targets.find((t) => t.type === 'page').webSocketDebuggerUrl);
    await new Promise((resolve, reject) => {
        ws.addEventListener('open', resolve);
        ws.addEventListener('error', () => reject(new Error('DevTools connection failed')));
    });

    let id = 0;
    let loadResolve;
    const pending = new Map();
    const requests = new Map();
    const t0 = Date.now();
    // requests of entry pages of the registers (the document and the prefetches)
    const entryPage = new RegExp(`/apps/${APP}/(people|places|noble-houses|organizations|bibliography)/[^/?]+$`);
    const send = (method, params = {}) => new Promise((resolve) => {
        pending.set(++id, resolve);
        ws.send(JSON.stringify({ id, method, params }));
    });
    ws.addEventListener('message', (event) => {
        const m = JSON.parse(event.data);
        if (m.id && pending.has(m.id)) {
            pending.get(m.id)(m.result);
            pending.delete(m.id);
            return;
        }
        const p = m.params;
        if (m.method === 'Network.requestWillBeSent' && entryPage.test(p.request.url)) {
            requests.set(p.requestId, { url: p.request.url, type: p.type, start: Date.now() - t0,
                purpose: p.request.headers['Sec-Purpose'] || p.request.headers.Purpose || '' });
        } else if (m.method === 'Network.responseReceived' && requests.has(p.requestId)) {
            const headers = Object.fromEntries(Object.entries(p.response.headers)
                .map(([k, v]) => [k.toLowerCase(), v]));
            Object.assign(requests.get(p.requestId), { status: p.response.status,
                cache: headers['x-page-cache'] || '', end: Date.now() - t0 });
        } else if (m.method === 'Page.loadEventFired' && loadResolve) {
            loadResolve();
        }
    });
    await send('Network.enable');
    await setBrowserCookies(send, new URL(server).origin, cookies);
    await send('Page.enable');

    const navigate = async (url) => {
        const start = Date.now();
        const loaded = new Promise((resolve) => { loadResolve = resolve; });
        await send('Page.navigate', { url });
        await Promise.race([loaded, sleep(60000).then(() => { throw new Error(`timeout loading ${url}`); })]);
        return Date.now() - start;
    };

    const short = (url) => url.replace(base, '');
    console.log(`entry: ${short(entryUrl)} (${browserPath})`);
    const entryTime = await navigate(entryUrl);
    console.log(`load of the entry: ${entryTime} ms; waiting ${opts.wait} s for the prefetch`);
    await sleep(waitMs);
    const found = JSON.parse((await send('Runtime.evaluate', {
        expression: `JSON.stringify({
            prefetch: [...document.querySelectorAll('link[rel=prefetch]')].map((l) => l.href),
            next: document.querySelector('a.entity-nav[rel=next]')?.href ?? null })`,
        returnByValue: true })).result.value);
    console.log(`prefetch links: ${found.prefetch.map(short).join(', ') || 'none'}`);
    let nextTime = null;
    if (found.next) {
        nextTime = await navigate(found.next);
        console.log(`load of the next entry ${short(found.next)}: ${nextTime} ms`);
        await sleep(500);
    } else {
        console.log('no link to the next entry');
    }

    console.log('requests of entry pages (start and duration in ms, kind, status, X-Page-Cache):');
    for (const r of requests.values()) {
        const duration = r.end === undefined ? 'open' : r.end - r.start;
        const kind = r.purpose ? `prefetch` : r.type;
        console.log(`  ${String(r.start).padStart(6)} ${String(duration).padStart(6)}  ${kind.padEnd(8)} ${r.status ?? '-'} ${(r.cache || '-').padEnd(6)} ${short(r.url)}`);
    }

    // checks
    const all = [...requests.values()];
    const errors = [];
    const entryRequest = all.find((r) => r.url === entryUrl && !r.purpose);
    if (entryRequest?.status !== 200) {
        errors.push(`entry page: HTTP ${entryRequest?.status ?? 'none'}`);
    }
    if (found.prefetch.length === 0) {
        errors.push('the entry page has no <link rel="prefetch">');
    }
    for (const url of found.prefetch) {
        const r = all.find((q) => q.url === url && q.purpose && q.start < (entryRequest?.start ?? 0) + entryTime + waitMs);
        if (!r) {
            errors.push(`not prefetched: ${short(url)}`);
        } else if (r.status !== 200) {
            errors.push(`prefetch of ${short(url)}: HTTP ${r.status ?? 'no response'}`);
        }
    }
    if (found.next) {
        const nextRequest = all.find((r) => r.url === found.next && !r.purpose);
        if (nextRequest?.cache !== 'hit') {
            errors.push(`next entry not from the page cache: X-Page-Cache ${nextRequest?.cache || 'none'}`);
        }
    }
    if (errors.length) {
        for (const e of errors) {
            console.error(`FAIL ${e}`);
        }
    } else {
        console.log(`OK   prefetch and page cache work${nextTime === null ? '' : `: next entry in ${nextTime} ms`}`);
        exitCode = 0;
    }
} catch (e) {
    console.error(`test-prefetch: ${e.message}`);
    exitCode = 1;
} finally {
    try { ws?.close(); } catch { /* already closed */ }
    browser.kill();
    await sleep(500);
    try { rmSync(profile, { recursive: true, force: true }); } catch { /* still locked by the browser */ }
}
process.exit(exitCode);
