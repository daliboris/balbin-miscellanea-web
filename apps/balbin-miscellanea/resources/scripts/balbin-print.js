/*
 * Script of the print output (output "print" of resources/odd/balbin.odd, model of text): loaded
 * at the end of the body of the print HTML, i.e. inside the iframe of pb-print-preview, before
 * paged.js starts the layout (it waits for the document to be parsed).
 *
 * The indexes after the text have one link (a.page-ref) per entry and page of the original
 * print; the page of the A4 print comes from target-counter (resources/odd/balbin.css). Several
 * pages of the original often fall on one A4 page ("6, 6"), which is known only after the
 * layout: the handler removes every link of an entry whose target lies on the same A4 page as
 * an earlier one, together with the separator ", " before it (a text node from the ODD).
 * The removal comes after the layout, so a shortened entry does not reflow the page (at most
 * a line stays empty at the foot of a column).
 *
 * Czech typography: a one-letter preposition or conjunction (k, s, v, z, o, u, a, i) must not
 * stay at the end of a line. CSS cannot express this; before the layout (beforeParsed) the
 * space after such a word becomes a no-break space. Text nodes are taken in document order,
 * so a word at the start of a node counts only when the previous text ends with a space.
 *
 * Without paged.js (Page Preview switched off, the raw print HTML) the script does nothing.
 */
(function () {
    if (!window.Paged) {
        return;
    }

    function pageOf(link) {
        const id = decodeURIComponent((link.getAttribute('href') || '').replace(/^#/, ''));
        const target = id && document.getElementById(id);
        const page = target && target.closest('.pagedjs_page');
        return page ? page.dataset.pageNumber : null;
    }

    const NBSP = String.fromCharCode(0xA0);
    // marks the start of a node that does not follow a space (no match at ^ there)
    const NO_START = String.fromCharCode(0xFFFF);
    // a one-letter word preceded by the start of the text, a space or an opening bracket/quote,
    // followed by a space and a further word (ONE_LETTER) or by the space ending the node; the
    // lookbehind does not consume the space before, so "a k Brnu" binds both words
    const ONE_LETTER = /(?<=^|[\s(\[„‚"'])([kKsSvVzZoOuUaAiI]) (?=\S)/g;
    const ONE_LETTER_AT_END = /(?<=^|[\s(\[„‚"'])([kKsSvVzZoOuUaAiI]) $/;

    const BLOCKS = 'p, h1, h2, h3, li, div, section, .margin-note, .footnote';

    function bindOneLetterWords(root) {
        const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
        let prevEndsWithSpace = true;
        let prevBlock = null;
        let node;
        while ((node = walker.nextNode())) {
            const text = node.nodeValue;
            if (!text) {
                continue;
            }
            // a new block (paragraph, heading, marginal summary, note) starts a new line
            const block = node.parentElement && node.parentElement.closest(BLOCKS);
            if (block !== prevBlock) {
                prevEndsWithSpace = true;
                prevBlock = block;
            }
            // a match at the very start of the node is real only after a space
            const start = prevEndsWithSpace ? text : NO_START + text;
            let out = start.replace(ONE_LETTER, '$1' + NBSP);
            // the space ending the node (the next word in the next node)
            out = out.replace(ONE_LETTER_AT_END, '$1' + NBSP);
            if (!prevEndsWithSpace) {
                out = out.slice(1);
            }
            if (out !== text) {
                node.nodeValue = out;
            }
            prevEndsWithSpace = /\s$/.test(text);
        }
    }

    class BalbinOneLetterWords extends Paged.Handler {
        beforeParsed(content) {
            // content: the children of the body (no body element)
            bindOneLetterWords(content);
        }
    }

    class BalbinIndexPages extends Paged.Handler {
        afterRendered() {
            document.querySelectorAll('.pagedjs_page .index-entry').forEach((entry) => {
                const seen = new Set();
                entry.querySelectorAll('a.page-ref').forEach((link) => {
                    const page = pageOf(link);
                    if (page === null) {
                        return;
                    }
                    if (seen.has(page)) {
                        const sep = link.previousSibling;
                        if (sep && sep.nodeType === Node.TEXT_NODE) {
                            sep.remove();
                        }
                        link.remove();
                    } else {
                        seen.add(page);
                    }
                });
            });
        }
    }

    Paged.registerHandlers(BalbinOneLetterWords, BalbinIndexPages);
})();
