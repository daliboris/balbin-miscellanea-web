/*
 * Own scripts of the edition (registered in config.json, script.custom).
 *
 * pb-tify (pb-components 3.6.x) creates its Tify viewer in _initViewer, called both by the
 * first pb-show-annotation of pb-facs-link (sets the manifest) and once pb-page-ready has
 * fired. When pb-show-annotation comes first, the second call destroys the viewer while it
 * is still loading and mounts a new one into the same container: depending on the timing
 * the page stayed empty or Tify reported "Error loading info file for page 1: Network
 * Error". The guard skips _initViewer when the viewer already shows the same manifest;
 * a new manifest (switching the witness) still creates a new viewer. Before pb-page-ready
 * the endpoint of pb-tify is not set yet (pbMixin sets it on pb-page-ready) and the
 * manifest URL was resolved as "<host>/undefined/api/manifest/…", a request answered with
 * 404; _initViewer is skipped until the endpoint is known, the call on pb-page-ready then
 * creates the viewer. The prototype is
 * patched inside customElements.define, before any pb-tify is upgraded (this classic
 * script runs before the module scripts of the components); whenDefined would come too
 * late, after the upgrade.
 *
 * The facsimile is a hidden tab of the side panel at first: Tify (OpenSeadragon) then
 * starts in a container of size 0 and computes the home view from it, so the image lay
 * outside the visible area until "Reset" was clicked. A side panel hidden by its toggle
 * has width 0 too; a page opened meanwhile is laid out at width 0 and ended tens of pixels
 * off once the panel was shown again.
 *
 * pb-tify is display: inline, so its own size is always 0: the size is measured on the
 * container it mounts Tify in (_container).
 *
 * Zoom and position (bounds of the viewport) are kept when the page changes: Tify's option
 * optionsResetOnPageChange (default ['pan']: move to the upper or left edge of the new
 * page) is emptied after the viewer is created. restoreWhenShown gives the hidden panel the
 * same behaviour: the bounds are
 * saved after every change of the view while pb-tify is visible, and when it grows from
 * size 0 they are applied again, at once and once more when the size has not changed for
 * SETTLE_MS (on showing, the grid column grows in steps: transition in layouts.css).
 * Without saved bounds (first display of the tab) the view is reset as by "Reset"
 * (Tify's resetScan).
 */
const SETTLE_MS = 250;

/*
 * The print preview (templates/print-preview.html of base10) extends the base layout, so the
 * profiles registers and iiif append their side panel (register pb-view, pb-tify) to it as to
 * every page with a document. The panel is removed before the components are upgraded (this
 * classic script runs before their module scripts), so it neither shows nor loads anything;
 * without the panel layouts.css gives its grid track 0.
 */
if (document.querySelector('pb-print-preview')) {
    document.querySelectorAll('.fixed-layout > .after, .fixed-layout > .after-top')
        .forEach((el) => el.remove());
}

/*
 * Side panels hidden by their toggles stay hidden on the pages of the text. layout.js (base10,
 * upstream-owned) only toggles the class hidden of the panel, its top bar (.before-top,
 * .after-top) and the class open of the toggle; nothing is stored, so after following an
 * entity link and going back in the browser the page was loaded anew with both panels shown.
 * The state of each panel is saved in sessionStorage when the page is left (pagehide) and
 * applied here, while the page is parsed and before the first paint (this classic script
 * runs at the end of body), so the panel does not slide out and back. Only pages with a
 * pb-document (the text): register and other pages keep their panels as configured. The
 * mobile toggles (class hidden-mobile) are left alone. The hidden facsimile panel is handled
 * by restoreWhenShown below (Tify starts at size 0).
 */
const PANEL_STATE_KEY = 'balbin.panels.hidden';

if (document.querySelector('pb-document') && !document.querySelector('pb-print-preview')) {
    const panels = ['before', 'after'];
    let saved = null;
    try {
        saved = JSON.parse(sessionStorage.getItem(PANEL_STATE_KEY) || 'null');
    } catch (e) {
        saved = null;
    }
    if (saved) {
        panels.forEach((side) => {
            const panel = document.querySelector(`.fixed-layout > .${side}`);
            if (!panel || typeof saved[side] !== 'boolean' || panel.classList.contains('hidden') === saved[side]) {
                return;
            }
            panel.classList.toggle('hidden', saved[side]);
            const top = document.querySelector(`.fixed-layout > .${side}-top`);
            if (top) {
                top.classList.toggle('hidden', saved[side]);
            }
            const toggle = document.querySelector(`.fixed-layout > .${side}-top .aside-toggle:not(.mobile)`);
            if (toggle) {
                // layout.js toggles open on every click; keep it in step with the panel
                toggle.classList.toggle('open');
            }
        });
    }
    window.addEventListener('pagehide', () => {
        const state = {};
        panels.forEach((side) => {
            const panel = document.querySelector(`.fixed-layout > .${side}`);
            if (panel) {
                state[side] = panel.classList.contains('hidden');
            }
        });
        try {
            sessionStorage.setItem(PANEL_STATE_KEY, JSON.stringify(state));
        } catch (e) {
            // storage unavailable (private mode, quota): the panels open as configured
        }
    });
}

function isShown(tify) {
    // pb-tify itself is display: inline (size always 0); measure the container it mounts Tify in
    const box = tify._container || tify;
    return box.clientWidth > 0 && box.clientHeight > 0;
}

function restoreView(tify) {
    if (!tify._tify) {
        return;
    }
    tify._tify.ready.then(() => {
        const { viewer } = tify._tify;
        if (tify._balbinBounds && viewer) {
            viewer.viewport.fitBounds(tify._balbinBounds, true);
        } else if (typeof tify._tify.resetScan === 'function') {
            tify._tify.resetScan();
        } else if (viewer) {
            viewer.viewport.goHome(true);
        }
    }).catch(() => {});
}

// save the bounds of the viewer after every change of the view, while pb-tify is visible
function trackView(tify, tries = 600) {
    const viewer = tify._tify && tify._tify.viewer;
    if (!viewer) {
        // the viewer exists only once Tify has mounted its scan view
        if (tries > 0) {
            requestAnimationFrame(() => trackView(tify, tries - 1));
        }
        return;
    }
    if (viewer._balbinTracked) {
        return;
    }
    viewer._balbinTracked = true;
    viewer.addHandler('animation-finish', () => {
        if (!tify._balbinSettling && isShown(tify)) {
            tify._balbinBounds = viewer.viewport.getBounds(true);
        }
    });
}

function restoreWhenShown(tify) {
    trackView(tify);
    if (tify._balbinResizeObserver || typeof ResizeObserver === 'undefined') {
        return;
    }
    let hidden = true;
    let timer = null;
    tify._balbinResizeObserver = new ResizeObserver((entries) => {
        const { width, height } = entries[entries.length - 1].contentRect;
        const empty = width === 0 || height === 0;
        if (empty) {
            clearTimeout(timer);
            tify._balbinSettling = false;
        } else {
            if (hidden) {
                // just shown: restore now (no visible jump if the size is final) and once it settles
                tify._balbinSettling = true;
                restoreView(tify);
            }
            if (tify._balbinSettling) {
                clearTimeout(timer);
                timer = setTimeout(() => {
                    restoreView(tify);
                    tify._balbinSettling = false;
                }, SETTLE_MS);
            }
        }
        hidden = empty;
    });
    tify._balbinResizeObserver.observe(tify._container || tify);
}

/*
 * Page change in pb-tify and the text. pb-tify (3.6.x) sends pb-refresh with the id of the
 * page (rendering of the canvas) on every page change, also when the text itself asked for
 * the page (pb-show-annotation of pb-facs-link: hover over a page number, emit-on-load).
 * In the chapter view the refresh reloaded the whole chapter, and the page break of the
 * chapter start (emit-on-load, balbin.odd) moved the viewer back to it: paging in Tify
 * from page 1 to 2 ended on 1, and hovering over the number of page 2 alternated between
 * 1 and 2 as long as the mouse stayed there (each reload put a new number under it).
 * - A page change asked for by the text is not sent back to it.
 * - Chapter view, page inside the shown chapter: the text scrolls to the page number at
 *   the top, without reloading.
 * - Chapter view, page in another chapter: the chapter is loaded and scrolled to the page
 *   (id + hash); the page markers of the new content are kept from moving the viewer
 *   until the content has settled (KEEP_MS after the last pb-update).
 */
const KEEP_MS = 1000;
let pageFromText = false;
let keepFacsimile = false;
let keepTimer = null;

document.addEventListener('pb-show-annotation', (ev) => {
    if (keepFacsimile) {
        // capture on document comes before the listener of pb-tify (bubble on document)
        ev.stopImmediatePropagation();
        return;
    }
    pageFromText = true;
    setTimeout(() => {
        pageFromText = false;
    });
}, true);

document.addEventListener('pb-update', () => {
    if (keepFacsimile) {
        clearTimeout(keepTimer);
        keepTimer = setTimeout(() => {
            keepFacsimile = false;
        }, KEEP_MS);
    }
});

function switchPageOfText(tify, canvas, switchPage) {
    if (pageFromText) {
        return;
    }
    const view = document.querySelector('main pb-view');
    const rendering = canvas && canvas.rendering && canvas.rendering[0];
    const id = rendering && new URL(rendering['@id']).searchParams.get('id');
    if (!id || !view || typeof view.getView !== 'function' || view.getView() !== 'div') {
        switchPage.call(tify, canvas);
        return;
    }
    const target = view.shadowRoot && view.shadowRoot.getElementById(id);
    if (target) {
        // not pb-refresh with hash: pb-view scrolls with block 'nearest', which hardly moves
        // when the page number is already visible at the bottom
        target.scrollIntoView({ block: 'start', behavior: 'smooth' });
    } else {
        keepFacsimile = true;
        tify.emitTo('pb-refresh', { id, hash: id });
    }
}

(() => {
    const define = customElements.define.bind(customElements);
    customElements.define = (name, constructor, options) => {
        if (name === 'pb-tify') {
            const proto = constructor.prototype;
            const initViewer = proto._initViewer;
            if (typeof initViewer === 'function') {
                proto._initViewer = function () {
                    // before pb-page-ready the endpoint is unknown: the manifest URL would be
                    // "undefined/api/manifest/…" (404); pb-page-ready calls _initViewer again
                    if (this.getEndpoint() === undefined) {
                        return;
                    }
                    if (this._tify && this.manifest
                        && this._tify.options.manifestUrl === this.toAbsoluteURL(this.manifest, this.getEndpoint())) {
                        return;
                    }
                    initViewer.call(this);
                    if (this._tify) {
                        // keep pan and zoom across pages (Tify's default ['pan'] moves the view
                        // to the upper or left edge of the new page); the Vue root shares this object
                        this._tify.options.optionsResetOnPageChange = [];
                    }
                    restoreWhenShown(this);
                };
            }
            const switchPage = proto._switchPage;
            if (typeof switchPage === 'function') {
                proto._switchPage = function (canvas) {
                    switchPageOfText(this, canvas, switchPage);
                };
            }
        }
        return define(name, constructor, options);
    };
})();

/*
 * Label of pb-select-feature after the translations are loaded: paper-dropdown-menu
 * computes the text of the selected item (selectedItemLabel) only when the selection
 * changes. On the first load this happens before i18n is ready, so the menu kept showing
 * the key (balbin.witness-onb) until another item was chosen. After every pb-i18n-update
 * the label is computed again from the (now translated) selected item.
 */
document.addEventListener('pb-i18n-update', () => {
    document.querySelectorAll('pb-select-feature').forEach(async (feature) => {
        await feature.updateComplete;
        // let lit render the translated items first
        requestAnimationFrame(() => {
            const menu = feature.shadowRoot && feature.shadowRoot.getElementById('menu');
            if (menu && typeof menu._selectedItemChanged === 'function') {
                menu._selectedItemChanged(menu.selectedItem);
            }
        });
    });
});

/*
 * Register sidebar and the switch between the page and the chapter view (pb-toggle-feature
 * name="view" in templates/balbin-blocks.html): the pb-view of the sidebar
 * (register-blocks.html of the profile registers) carries the attribute view of the page
 * as loaded, and pb-view takes the view from the shared state only when it has no such
 * attribute. With it the sidebar kept listing the entries of one page in the chapter view.
 * The attribute is removed before the components are upgraded (this script runs at the
 * end of the body, before their module scripts); pb-view then takes the view from
 * pb-document (the same value) and later from the toggle.
 */
document.querySelectorAll('pb-view[view]').forEach((view) => {
    if (view.querySelector(':scope > pb-param[name="mode"][value="register"]')) {
        view.removeAttribute('view');
    }
});

/*
 * The register sidebar follows the text. Its pb-view (register-blocks.html of the profile
 * registers) has disable-history: on the first load it ignores the id in the URL and
 * loaded the start of the document (the title of the book, empty lists), and it pages by
 * pb-navigate from its own position, so after a page opened by URL it kept showing the
 * entries of another page. With on-update it loads only after a pb-update of the text
 * (also the first one, after the server-rendered page) with the same id and root
 * (detail id, position); its own paging is switched off, the reload after the text does
 * it. Set before the components are upgraded (the instance property shadows the method).
 */
document.querySelectorAll('pb-view[disable-history]').forEach((view) => {
    if (view.querySelector(':scope > pb-param[name="mode"][value="register"]')) {
        view.setAttribute('on-update', '');
        view.navigate = () => {};
    }
});

/*
 * Collapsible lists of the register sidebar (details.register-list, balbin.odd: one per
 * register, the summary gives its name and the number of entries). A switch in the header
 * of the register panel decides whether the lists of a newly loaded page or chapter are
 * open or closed; switching it opens or closes the lists shown at once. The choice is kept
 * in localStorage (default: open, as before). The server renders the lists open; they are
 * set on pb-update of the register pb-view, which comes before the browser paints the new
 * content (pb-view emits it in updateComplete, a microtask after rendering). Opening or
 * closing a single list by its summary does not change the switch.
 */
const REGISTERS_OPEN_KEY = 'balbin.registers-open';

function isRegisterView(el) {
    return el && el.localName === 'pb-view'
        && !!el.querySelector(':scope > pb-param[name="mode"][value="register"]');
}

function registersOpen() {
    try {
        return localStorage.getItem(REGISTERS_OPEN_KEY) !== 'false';
    } catch (e) {
        return true;
    }
}

function setRegisterLists(view, open) {
    if (view.shadowRoot) {
        view.shadowRoot.querySelectorAll('details.register-list').forEach((details) => {
            details.open = open;
        });
    }
}

document.querySelectorAll('pb-view').forEach((view) => {
    if (!isRegisterView(view)) {
        return;
    }
    const header = document.createElement('div');
    header.className = 'register-panel-header';
    const label = document.createElement('label');
    label.className = 'register-open-toggle';
    const checkbox = document.createElement('input');
    checkbox.type = 'checkbox';
    checkbox.checked = registersOpen();
    const text = document.createElement('pb-i18n');
    text.setAttribute('key', 'balbin.registers-open');
    text.textContent = 'Expanded lists';
    label.append(checkbox, ' ', text);
    header.append(label);
    view.before(header);
    checkbox.addEventListener('change', () => {
        try {
            localStorage.setItem(REGISTERS_OPEN_KEY, String(checkbox.checked));
        } catch (e) {
            // storage unavailable: the choice holds until the page is left
        }
        view._balbinRegistersOpen = checkbox.checked;
        setRegisterLists(view, checkbox.checked);
    });
    view._balbinRegistersOpen = checkbox.checked;
});

document.addEventListener('pb-update', (ev) => {
    const view = ev.target;
    if (isRegisterView(view)) {
        setRegisterLists(view, view._balbinRegistersOpen !== false);
    }
});

/*
 * Table of contents. Its links are built for the view of the request, by default the page
 * view: the link of a chapter or subchapter points to the page break before its heading,
 * which mostly lies in the previous chapter, and has no anchor. With view=div the links
 * point to the divisions themselves (xml:id) and a subchapter gets its id as hash; the
 * server accepts a division in both views (modules/navigation-tei.xql: its chapter, or the
 * page where it starts). The URL of the pb-load (content.html of base10) is changed before
 * the components are upgraded.
 */
document.querySelectorAll('pb-load.toc[url*="/contents"]').forEach((toc) => {
    const url = toc.getAttribute('url');
    if (!/[?&]view=/.test(url)) {
        toc.setAttribute('url', `${url}${url.includes('?') ? '&' : '?'}view=div`);
    }
});

/*
 * Scrolling to the target of a link of the table of contents (division) or of a page
 * change in the facsimile viewer into another chapter (hash). pb-view scrolls to the hash
 * with block 'nearest' only, so a subchapter further down ended at the bottom of the
 * window. When the target is already in the text, it is scrolled to the top without
 * reloading (chapter view); otherwise the hash is taken from the event (pb-view does not scroll) and the
 * target is scrolled to the top after the text has been loaded (pb-update of the main
 * pb-view).
 */
let pendingScroll = null;

function scrollToTop(target) {
    target.scrollIntoView({ block: 'start', behavior: 'smooth' });
}

document.addEventListener('pb-refresh', (ev) => {
    const detail = ev.detail;
    const fromToc = ev.composedPath().some((el) => el.matches && el.matches('pb-load.toc'));
    if (!detail || !(detail.hash || (fromToc && detail.id))) {
        return;
    }
    const view = document.querySelector('main pb-view');
    if (!view || !view.shadowRoot) {
        return;
    }
    const targetId = detail.hash || detail.id;
    const target = view.shadowRoot.getElementById(targetId);
    // only in the chapter view: the page view has a copy of the division on each of its
    // pages, so a target found there need not be its start
    if (target && view.getView() === 'div') {
        ev.stopImmediatePropagation();
        scrollToTop(target);
        return;
    }
    pendingScroll = targetId;
    delete detail.hash;
}, true);

document.addEventListener('pb-update', (ev) => {
    const view = document.querySelector('main pb-view');
    if (!pendingScroll || ev.target !== view) {
        return;
    }
    const targetId = pendingScroll;
    pendingScroll = null;
    view.updateComplete.then(() => requestAnimationFrame(() => {
        const target = view.shadowRoot.getElementById(targetId);
        if (target) {
            scrollToTop(target);
        }
    }));
});

/*
 * Current section in the table of contents. pb-link of pb-components marks itself active
 * only on pb-visible, which nothing in balbin.odd emits, so the table of contents showed
 * no current entry. After every pb-update of the main pb-view (and once for the
 * fragment rendered on the server, and again when the table of contents has been
 * loaded), the division where the displayed passage starts is looked up and its link
 * gets the class active (styled by toc.css of the theme and resources/css/balbin.css) and
 * aria-current; the details around it are opened and it is scrolled into view of the
 * panel.
 *
 * Divisions are rendered as elements whose id is the xml:id of the div, the same id as
 * xml-id of the link (view=div of the table of contents, see above). Page view: the
 * division is the innermost one around the first text after the page break of the page
 * (a page break at the very end of a chapter, followed by the next chapter, belongs to
 * the next one); the pages of the fragment are copies of their divisions, so only those
 * divisions are in the fragment. Chapter view: the chapter itself (the first division of
 * the fragment); a subchapter reached through the table of contents leaves the chapter
 * marked.
 */
const tocState = { id: null };

function tocElement() {
    return document.querySelector('pb-load.toc');
}

function tocSectionIds(toc) {
    return new Set(Array.from(toc.querySelectorAll('pb-link[xml-id]'), (link) => link.getAttribute('xml-id')));
}

function firstTextAfter(node, container) {
    const walker = document.createTreeWalker(container, NodeFilter.SHOW_TEXT, {
        acceptNode: (text) => (
            text.data.trim() && !node.contains(text) && (node.compareDocumentPosition(text) & Node.DOCUMENT_POSITION_FOLLOWING)
                ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_SKIP
        ),
    });
    return walker.nextNode();
}

function currentSectionId(view, ids) {
    const root = view && view.shadowRoot;
    if (!root || ids.size === 0) {
        return null;
    }
    const isSection = (el) => el.id && ids.has(el.id);
    const mode = typeof view.getView === 'function' ? view.getView() : view.view;
    if (mode !== 'div') {
        const pb = root.querySelector('.tei-pb');
        const start = pb && firstTextAfter(pb, root);
        for (let el = start && start.parentElement; el; el = el.parentElement) {
            if (isSection(el)) {
                return el.id;
            }
        }
    }
    const first = Array.from(root.querySelectorAll('[id]')).find(isSection);
    return first ? first.id : null;
}

function markTocSection(toc, id) {
    const link = id ? toc.querySelector(`pb-link[xml-id="${CSS.escape(id)}"]`) : null;
    toc.querySelectorAll('pb-link.active').forEach((other) => {
        if (other !== link) {
            other.classList.remove('active');
            other.removeAttribute('aria-current');
        }
    });
    if (!link || link.classList.contains('active')) {
        return;
    }
    link.classList.add('active');
    link.setAttribute('aria-current', 'location');
    for (let details = link.parentElement && link.parentElement.closest('details'); details;
        details = details.parentElement && details.parentElement.closest('details')) {
        details.open = true;
    }
    // not while the panel is hidden: the window itself would be scrolled
    if (link.getClientRects().length > 0) {
        link.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    }
}

/* returns true when both the text and the table of contents were there */
function updateTocSection() {
    const toc = tocElement();
    const view = document.querySelector('main pb-view');
    if (!toc || !view) {
        return false;
    }
    const ids = tocSectionIds(toc);
    const id = currentSectionId(view, ids);
    if (id) {
        tocState.id = id;
    }
    if (ids.size > 0 && tocState.id) {
        markTocSection(toc, tocState.id);
        return true;
    }
    return false;
}

if (tocElement()) {
    document.addEventListener('pb-update', (ev) => {
        const view = document.querySelector('main pb-view');
        if (ev.target === view) {
            view.updateComplete.then(() => requestAnimationFrame(updateTocSection));
        }
    });
    tocElement().addEventListener('pb-results-received', () => setTimeout(updateTocSection, 0));
    const markInitial = (tries = 50) => {
        if (!updateTocSection() && tries > 0) {
            setTimeout(() => markInitial(tries - 1), 200);
        }
    };
    window.addEventListener('load', () => markInitial());
}

/*
 * Highlighting of an entity coming from its register page (URL parameter entity, set by the
 * links of the snippets in balbin.odd). The ODD gives the references the class
 * entity-highlight when pb-view sends the parameter (user.entity), which it does for every
 * fragment it loads itself; the first fragment, however, is rendered on the server
 * (page:content in templates/pages/basic.html) without the URL parameters. The references
 * are found here by their link to the register page (…/<key>), after every pb-update of the
 * text and once for the server-side rendered fragment.
 */
function entityKey() {
    return new URLSearchParams(window.location.search).get('entity');
}

function highlightEntity(view) {
    const key = entityKey();
    if (!key || !view || !view.shadowRoot) {
        return 0;
    }
    let found = 0;
    view.shadowRoot.querySelectorAll('a.entity').forEach((ref) => {
        const href = ref.getAttribute('href') || '';
        if (href.endsWith('/' + key)) {
            ref.classList.add('entity-highlight');
            found++;
        }
    });
    return found;
}

if (entityKey()) {
    document.addEventListener('pb-update', (ev) => {
        const view = document.querySelector('main pb-view');
        if (ev.target === view) {
            view.updateComplete.then(() => highlightEntity(view));
        }
    });
    const highlightInitial = (tries = 50) => {
        if (highlightEntity(document.querySelector('main pb-view')) === 0 && tries > 0) {
            setTimeout(() => highlightInitial(tries - 1), 200);
        }
    };
    window.addEventListener('load', () => highlightInitial());
}

/*
 * Register page of a person or place: the last item of the breadcrumb shows the name of
 * the heading (h1.entity-name, balbin.odd: first name with @type='header', then main).
 * The breadcrumb comes from templates/person.html and place.html of the profile registers
 * (upstream-owned, .jinks.json), which take the main name; noble-house.html and
 * organization.html are own templates and already use the header name.
 */
document.addEventListener('DOMContentLoaded', () => {
    const heading = document.querySelector('main h1.entity-name');
    const last = document.querySelector('header.content-top nav[aria-label="breadcrumb"] li:last-child');
    if (heading && last && !last.querySelector('a')) {
        const name = heading.textContent.replace(/\s+/g, ' ').trim();
        if (name) {
            last.textContent = name;
        }
    }
});

/*
 * Register page of an entry: the arrow keys left and right open the previous and the next
 * entry (links a.entity-nav of templates/balbin-blocks.html), as they turn the pages of the
 * text (pb-navigation keyboard="left"/"right"). Not while typing in a field or with a
 * modifier key.
 */
document.addEventListener('keydown', (ev) => {
    if (ev.defaultPrevented || ev.altKey || ev.ctrlKey || ev.metaKey || ev.shiftKey) {
        return;
    }
    const rel = ev.key === 'ArrowLeft' ? 'prev' : ev.key === 'ArrowRight' ? 'next' : null;
    if (!rel) {
        return;
    }
    const target = ev.composedPath()[0];
    if (target instanceof HTMLElement && (target.isContentEditable || target.closest('input, textarea, select'))) {
        return;
    }
    const link = document.querySelector(`.toolbar a.entity-nav[rel="${rel}"]`);
    if (link) {
        ev.preventDefault();
        window.location.href = link.href;
    }
});

/*
 * Login required: modules/page-cache.xql redirects an anonymous user from a page of the
 * edition to the start page with the requested path in the fragment
 * (index.html#login=%2Fpeople%2Fwikidata-Q868, relative to the app). Here the visible
 * pb-login of the menu gets "auto" (pb-components 3.6.8: it then opens its login dialog by
 * itself when the check of the session finds no user) and a notice in its slot
 * "information"; after a successful login (event pb-login with a user) the browser goes
 * back to the path. Only a path inside the app is followed (no redirect to another site).
 * A user outside the group tei is refused by pb-login itself (group="tei" of the menu).
 * The menu holds two pb-login (menu.html, menu-mobile.html), only the visible one is used.
 * pb-login checks the session on connect; this runs on DOMContentLoaded, after the module
 * scripts have upgraded it but before the answer arrives, so "auto" is set in time.
 */
document.addEventListener('DOMContentLoaded', () => {
    const match = window.location.hash.match(/^#login=(.*)$/);
    if (!match) {
        return;
    }
    // root of the app: the start page lies in it (…/index.html)
    const appRoot = new URL('.', window.location.href);
    let target = null;
    try {
        const path = decodeURIComponent(match[1]).replace(/^\/+/, '');
        const url = new URL(path, appRoot);
        if (url.origin === appRoot.origin && url.pathname.startsWith(appRoot.pathname)) {
            target = url;
        }
    } catch (e) {
        // malformed fragment: show the notice, stay on the start page
    }
    const logins = [...document.querySelectorAll('pb-login')];
    const login = logins.find((el) => el.getClientRects().length > 0) ?? logins[0];
    if (!login) {
        return;
    }
    const notice = document.createElement('p');
    notice.slot = 'information';
    notice.className = 'login-required';
    const text = document.createElement('pb-i18n');
    text.setAttribute('key', 'balbin.login-required');
    text.textContent = 'The edition is open to logged in users only. Please log in.';
    notice.append(text);
    login.append(notice);
    login.auto = true;
    document.addEventListener('pb-login', (ev) => {
        if (ev.detail?.user && login.loggedIn) {
            window.location.replace(target ? target.href : appRoot.href);
        }
    });
});
