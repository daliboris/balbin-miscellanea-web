// Print a document of the app to PDF the way the print preview (pb-print-preview, paged.js) shows
// it: a headless Edge/Chrome loads the print HTML with the paged.js polyfill, the script waits
// until paged.js has finished the layout and saves the PDF (Page.printToPDF over the DevTools
// protocol). "--print-to-pdf" of the browser does not wait for paged.js (empty or half PDF).
//
// Called by scripts/print-pdf.ps1 and scripts/print-pdf.sh (help and defaults there); needs
// Node 22+ (global fetch and WebSocket) and Edge or Chrome.
//
// The browser is logged in as a reader (login.mjs): the data may be read only by the group tei.
//
// Options: --document <path in data/>  --out <file.pdf>  --port <n>  --browser <exe>
//          --timeout <s>  --url <print URL, replaces --document/--port>
//          --reader <user in group tei>  --reader-password <password>
// Exit codes: 0 PDF written, 1 failure (browser, server, no pages, timeout), 2 bad arguments.
import { spawn } from 'node:child_process';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { cookieHeader, login, setBrowserCookies } from './login.mjs';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const APP = 'balbin-miscellanea';

function fail(message, code = 1) {
    console.error(`print-pdf: ${message}`);
    process.exit(code);
}

const opts = { document: null, out: null, port: '8091', browser: null, timeout: '600', url: null,
    reader: 'tei', 'reader-password': 'simple' };
const args = process.argv.slice(2);
for (let i = 0; i < args.length; i++) {
    const key = args[i].replace(/^--/, '');
    if (!(key in opts) || i + 1 >= args.length) {
        fail(`unknown option or missing value: ${args[i]}`, 2);
    }
    opts[key] = args[++i];
}
if (!opts.out || (!opts.document && !opts.url)) {
    fail('--out and --document (or --url) are required', 2);
}
const timeoutMs = Number(opts.timeout) * 1000;
if (!(timeoutMs > 0)) {
    fail(`--timeout must be a positive number of seconds: ${opts.timeout}`, 2);
}

// the URL of the iframe of pb-print-preview (styles of the template print-preview.html, the
// polyfill and interface.css of pb-components of the app's version)
function printUrl() {
    if (opts.url) {
        return opts.url;
    }
    const context = JSON.parse(readFileSync(join(ROOT, 'apps', APP, 'context.json'), 'utf8'));
    const cdn = `${context.script.cdn}@${context.script.webcomponents}`;
    const base = `http://localhost:${opts.port}/exist/apps/${APP}`;
    const params = new URLSearchParams();
    params.set('odd', 'balbin.odd');
    params.set('base', `${base}/data/`);
    for (const style of ['resources/fonts/font.css', 'resources/css/jinks-variables.css', 'resources/css/print.css']) {
        params.append('style', `${base}/${style}`);
    }
    params.set('wc', 'true');
    params.set('script', `${cdn}/lib/paged.polyfill.js`);
    params.append('style', `${cdn}/css/pagedjs/interface.css`);
    return `${base}/api/document/${encodeURIComponent(opts.document)}/print?${params}`;
}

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

const url = printUrl();
const browser = findBrowser();
if (!browser) {
    fail('no Edge or Chrome found; give --browser or BROWSER');
}

// log in as a reader (the app lies below /apps/<APP> of the print URL)
const appPath = `/apps/${APP}`;
if (!url.includes(appPath)) {
    fail(`the print URL does not lie in ${appPath}: ${url}`, 2);
}
let cookies;
try {
    cookies = await login(url.slice(0, url.indexOf(appPath) + appPath.length), opts.reader, opts['reader-password']);
} catch (e) {
    fail(e.message);
}

// the print HTML must answer before the browser starts (clear message when the server is down)
try {
    const res = await fetch(url, { headers: { Cookie: cookieHeader(cookies) } });
    if (!res.ok) {
        fail(`print HTML: HTTP ${res.status} for ${url}`);
    }
} catch (e) {
    fail(`server not reachable: ${e.message} (${url})`);
}

const profile = mkdtempSync(join(tmpdir(), 'print-pdf-'));
const proc = spawn(browser, ['--headless=new', '--disable-gpu', '--no-first-run',
    '--remote-debugging-port=0', `--user-data-dir=${profile}`, 'about:blank'], { stdio: 'ignore' });

let ws;
function cleanup() {
    try { ws && ws.close(); } catch (e) { /* closed */ }
    try { proc.kill(); } catch (e) { /* gone */ }
    // the browser keeps the profile locked for a moment
    setTimeout(() => { try { rmSync(profile, { recursive: true, force: true }); } catch (e) { /* locked */ } }, 500);
}

try {
    // the browser writes its DevTools port into the profile (port 0 = any free port)
    let port;
    for (let i = 0; i < 100 && !port; i++) {
        await sleep(100);
        const file = join(profile, 'DevToolsActivePort');
        if (existsSync(file)) {
            port = readFileSync(file, 'utf8').split('\n')[0].trim();
        }
    }
    if (!port) {
        throw new Error(`browser did not start: ${browser}`);
    }
    const target = await (await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' })).json();
    ws = new WebSocket(target.webSocketDebuggerUrl);
    await new Promise((res, rej) => {
        ws.addEventListener('open', res);
        ws.addEventListener('error', () => rej(new Error('DevTools connection failed')));
    });
    let id = 0;
    const pending = new Map();
    ws.addEventListener('message', (ev) => {
        const msg = JSON.parse(ev.data);
        if (msg.id && pending.has(msg.id)) {
            pending.get(msg.id)(msg);
            pending.delete(msg.id);
        }
    });
    const send = (method, params = {}) => new Promise((res) => {
        const mid = ++id;
        pending.set(mid, res);
        ws.send(JSON.stringify({ id: mid, method, params }));
    });
    const evaluate = async (expression) =>
        (await send('Runtime.evaluate', { expression, returnByValue: true })).result?.result?.value;

    await setBrowserCookies(send, new URL(url).origin, cookies);
    await send('Page.enable');
    await send('Page.navigate', { url });

    // paged.js has finished when the number of pages has not changed for 4 s after the load
    const t0 = Date.now();
    let last = -1;
    let stable = 0;
    while (stable < 4) {
        if (Date.now() - t0 > timeoutMs) {
            throw new Error(`timeout after ${opts.timeout} s (pages so far: ${Math.max(last, 0)})`);
        }
        await sleep(1000);
        const pages = await evaluate("document.readyState === 'complete' ? document.querySelectorAll('.pagedjs_page').length : -1");
        stable = pages > 0 && pages === last ? stable + 1 : 0;
        last = pages;
    }

    const pdf = await send('Page.printToPDF', { preferCSSPageSize: true, printBackground: true });
    if (!pdf.result?.data) {
        throw new Error(`printToPDF failed: ${JSON.stringify(pdf.error || pdf)}`);
    }
    const out = resolve(opts.out);
    mkdirSync(dirname(out), { recursive: true });
    writeFileSync(out, Buffer.from(pdf.result.data, 'base64'));
    console.log(`print-pdf: ${last} pages in ${Math.round((Date.now() - t0) / 1000)} s -> ${out}`);
    cleanup();
    setTimeout(() => process.exit(0), 600);
} catch (e) {
    cleanup();
    console.error(`print-pdf: ${e.message}`);
    setTimeout(() => process.exit(1), 600);
}
