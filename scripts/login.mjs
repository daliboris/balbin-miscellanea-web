// Login of the headless browser of print-pdf.mjs and test-prefetch.mjs: the edition may be
// read only by a member of the group tei (modules/page-cache.xql, docs/development.md,
// section "Login"). The script logs in through /api/login of the app, as pb-login does,
// and hands the session cookies to the browser, so the browser sends them to the server
// only (basic auth set as an extra header would go to the CDN of pb-components too).

// log in as $user at the app $appBase (e.g. http://localhost:8091/exist/apps/balbin-miscellanea);
// returns the cookies as [{ name, value, path }]; throws when the login fails or the user
// is not in the group tei
export async function login(appBase, user, password) {
    const body = new URLSearchParams({ user, password });
    let response;
    try {
        response = await fetch(`${appBase}/api/login`, { method: 'POST', body });
    } catch (e) {
        throw new Error(`server not reachable: ${e.cause?.code ?? e.message} (${appBase})`);
    }
    const info = response.ok ? await response.json().catch(() => ({})) : {};
    if (!response.ok || info.user !== user) {
        throw new Error(`login of ${user} failed: HTTP ${response.status}`);
    }
    if (!(info.groups ?? []).includes('tei') && !info.dba) {
        throw new Error(`user ${user} is not in the group tei; the pages need a reader`);
    }
    return response.headers.getSetCookie().map((cookie) => {
        const [pair, ...attributes] = cookie.split(';');
        const eq = pair.indexOf('=');
        const path = attributes.map((a) => a.trim()).find((a) => /^path=/i.test(a));
        return { name: pair.slice(0, eq).trim(), value: pair.slice(eq + 1).trim(),
            path: path ? path.slice(5) : '/' };
    });
}

// the Cookie header for fetch
export function cookieHeader(cookies) {
    return cookies.map((c) => `${c.name}=${c.value}`).join('; ');
}

// give the cookies to the browser over the DevTools protocol; $send(method, params) sends
// a command, $origin is e.g. http://localhost:8091
export async function setBrowserCookies(send, origin, cookies) {
    await send('Network.enable');
    for (const c of cookies) {
        await send('Network.setCookie', { name: c.name, value: c.value, url: `${origin}${c.path}`, path: c.path });
    }
}
