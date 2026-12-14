xquery version "3.1";

(:~
 : <div xml:lang="en">
 :   <p>Cache of the rendered HTML pages. The template engine of Jinks parses the templates,
 :   generates XQuery and evaluates it on every request (~0.7 s a page, docs/gotchas.md);
 :   the pages change only when the data, the templates, the code or the ODD change. The
 :   routes of <code>page-cache.json</code> (the HTML pages of <code>api.json</code>,
 :   <code>registers-api.json</code> and <code>balbin-api.json</code>, same paths and
 :   parameters) call the handlers of the profiles through <code>pc:cached</code>.</p>
 :   <p>The key holds a stamp (latest modification of the data and of the parts of the app
 :   the pages depend on), the URI, the query string, the language of the page and the
 :   context path, and the groups of the user (users with the same groups share the pages;
 :   a page may show other content to other groups, e.g. <code>sm:has-access</code> in
 :   browse.xqm). Only GET requests are cached. The pages are kept as
 :   serialized strings in the eXist-db cache <code>$pc:NAME</code> (in memory, lost on
 :   restart) and parsed again when served. The header <code>X-Page-Cache</code> tells
 :   <code>hit</code>, <code>miss</code>, <code>bypass</code> or <code>denied</code>.</p>
 :   <p>Fragments that do not depend on the user (the table of contents of a document,
 :   the popover of a register entry in <code>balbin-api.xql</code>) are cached once for
 :   all users.</p>
 :   <p>Login: the edition may be read only by the members of <code>$pc:READERS</code>
 :   and by DBAs (<code>pc:is-reader</code>); the data are closed to others by
 :   <code>src/xquery/set-data-permissions.xq</code>. Every handler checks it before the
 :   cache: an anonymous user is redirected from a page to the public start page
 :   (<code>$pc:PUBLIC-PAGES</code>) and gets 401 for a fragment
 :   (<code>pc:deny</code>).</p>
 : </div>
 : <div xml:lang="cs">
 :   <p>Cache vykreslených HTML stránek. Šablonový systém Jinks při každém požadavku parsuje
 :   šablony, generuje XQuery a vyhodnocuje ho (~0,7 s na stránku, docs/gotchas.md); stránky
 :   se mění jen se změnou dat, šablon, kódu nebo ODD. Trasy <code>page-cache.json</code>
 :   (HTML stránky z <code>api.json</code>, <code>registers-api.json</code>
 :   a <code>balbin-api.json</code>, stejné cesty a parametry) volají obslužné funkce profilů
 :   přes <code>pc:cached</code>.</p>
 :   <p>Klíč tvoří razítko (poslední změna dat a částí aplikace, na kterých stránky závisejí),
 :   URI, query string, jazyk stránky, kontextová cesta a skupiny uživatele (uživatelé se
 :   stejnými skupinami sdílejí stránky; jiným skupinám může stránka ukázat jiný obsah, např.
 :   <code>sm:has-access</code> v browse.xqm). Cachují se jen požadavky GET. Stránky se
 :   ukládají jako serializované řetězce
 :   do cache eXist-db <code>$pc:NAME</code> (v paměti, po restartu prázdná) a při vrácení se
 :   znovu parsují. Hlavička <code>X-Page-Cache</code> uvádí <code>hit</code>,
 :   <code>miss</code>, <code>bypass</code> nebo <code>denied</code>.</p>
 :   <p>Fragmenty, které nezávisejí na uživateli (obsah dokumentu, popover záznamu
 :   rejstříku v <code>balbin-api.xql</code>), se cachují jednou pro všechny uživatele.</p>
 :   <p>Přihlášení: edici smějí číst jen členové <code>$pc:READERS</code> a DBA
 :   (<code>pc:is-reader</code>); ostatním data uzavírá
 :   <code>src/xquery/set-data-permissions.xq</code>. Každá obslužná funkce to ověří před
 :   cache: anonymní uživatel je ze stránky přesměrován na veřejnou úvodní stránku
 :   (<code>$pc:PUBLIC-PAGES</code>) a pro fragment dostane 401 (<code>pc:deny</code>).</p>
 : </div>
 :)
module namespace pc="https://balbin-miscellanea.example.org/ns/page-cache";

import module namespace roaster="http://e-editiones.org/roaster";
import module namespace config="http://www.tei-c.org/tei-simple/config" at "config.xqm";
import module namespace vapi="http://teipublisher.com/api/view" at "lib/api/view.xql";
import module namespace rview="http://teipublisher.com/api/registers/view" at "registers-api.xql";
import module namespace page="http://teipublisher.com/ns/templates/page" at "templates/page.xqm";
import module namespace dapi="http://teipublisher.com/api/documents" at "lib/api/document.xql";
import module namespace bm="https://balbin-miscellanea.example.org/ns/api" at "balbin-api.xql";

(:~
 : <div xml:lang="en"><p>Name of the eXist-db cache holding the pages.</p></div>
 : <div xml:lang="cs"><p>Název cache eXist-db, ve které jsou stránky.</p></div>
 :)
declare variable $pc:NAME := "balbin-miscellanea-pages";

(:~
 : <div xml:lang="en"><p>Most pages kept; the least recently used go first. A page has
 : 15–25 k characters, ~45 kB in memory (UTF-16), so 2,000 pages take up to ~90 MB of the
 : heap. The registers have ~2,700 entries.</p></div>
 : <div xml:lang="cs"><p>Nejvíc uchovaných stránek; nejdřív se odstraní nejdéle nepoužité.
 : Stránka má 15–25 tis. znaků, v paměti ~45 kB (UTF-16), 2000 stránek tedy zabere až
 : ~90 MB haldy. Rejstříky mají ~2700 záznamů.</p></div>
 :)
declare variable $pc:MAX-PAGES := 2000;

(:~
 : <div xml:lang="en"><p>Collections whose resources, at any depth, the pages depend on:
 : the data, the templates, the XQuery code, the compiled ODD and its source.</p></div>
 : <div xml:lang="cs"><p>Kolekce, na jejichž zdrojích (v libovolné hloubce) stránky závisejí:
 : data, šablony, kód XQuery, zkompilované ODD a jeho zdroj.</p></div>
 :)
declare variable $pc:WATCHED := (
    $config:data-root,
    (: public, readable for guest, who cannot list the data collection itself :)
    $config:data-root || "/landing",
    $config:app-root || "/templates",
    $config:app-root || "/modules",
    $config:app-root || "/transform",
    $config:app-root || "/resources/odd"
);

(:~
 : <div xml:lang="en"><p>Groups whose members may read the edition (besides DBAs); the
 : accounts come from the package balbin-users. Keep in sync with
 : <code>src/xquery/set-data-permissions.xq</code>.</p></div>
 : <div xml:lang="cs"><p>Skupiny, jejichž členové smějí číst edici (kromě DBA); účty
 : pocházejí z balíčku balbin-users. Udržovat ve shodě se
 : <code>src/xquery/set-data-permissions.xq</code>.</p></div>
 :)
declare variable $pc:READERS := "tei";

(:~
 : <div xml:lang="en"><p>HTML templates (<code>/{file}.html</code>) open to anonymous
 : users; the first one is the target of the redirect of <code>pc:deny</code>.</p></div>
 : <div xml:lang="cs"><p>HTML šablony (<code>/{file}.html</code>) přístupné anonymním
 : uživatelům; první je cílem přesměrování <code>pc:deny</code>.</p></div>
 :)
declare variable $pc:PUBLIC-PAGES := "index";

(:~
 : <div xml:lang="en"><p>Handler of the pages rendered by <code>vapi:html</code> (HTML
 : templates, the register lists).</p></div>
 : <div xml:lang="cs"><p>Obslužná funkce stránek vykreslovaných <code>vapi:html</code>
 : (HTML šablony, seznamy rejstříků).</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @return <span xml:lang="en">the page</span> <span xml:lang="cs">stránka</span>
 :)
declare function pc:html($request as map(*)) {
    pc:guarded($request, vapi:html#1, $request?parameters?file = $pc:PUBLIC-PAGES)
};

(:~
 : <div xml:lang="en"><p>Handler of the pages of a document (<code>vapi:view</code>).</p></div>
 : <div xml:lang="cs"><p>Obslužná funkce stránek dokumentu (<code>vapi:view</code>).</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @return <span xml:lang="en">the page</span> <span xml:lang="cs">stránka</span>
 :)
declare function pc:view($request as map(*)) {
    pc:guarded($request, vapi:view#1, false())
};

(:~
 : <div xml:lang="en"><p>Handler of the print preview of a document
 : (<code>/print/{docid}</code>, <code>vapi:view</code>): access check only, not cached
 : (the page holds the whole document).</p></div>
 : <div xml:lang="cs"><p>Obslužná funkce tiskového náhledu dokumentu
 : (<code>/print/{docid}</code>, <code>vapi:view</code>): jen kontrola přístupu, necachuje
 : se (stránka obsahuje celý dokument).</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @return <span xml:lang="en">the page</span> <span xml:lang="cs">stránka</span>
 :)
declare function pc:print($request as map(*)) {
    if (pc:is-reader()) then
        vapi:view($request)
    else
        pc:deny(true())
};

(:~
 : <div xml:lang="en"><p>Handler of the pages of a register entry
 : (<code>rview:detail-html</code>).</p></div>
 : <div xml:lang="cs"><p>Obslužná funkce stránek záznamu rejstříku
 : (<code>rview:detail-html</code>).</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @return <span xml:lang="en">the page</span> <span xml:lang="cs">stránka</span>
 :)
declare function pc:detail($request as map(*)) {
    pc:guarded($request, rview:detail-html#1, false())
};

(:~
 : <div xml:lang="en"><p>Handler of the table of contents of a document
 : (<code>dapi:table-of-contents</code>, ~2.5 s for the edition); cached once for all
 : readers, the table does not depend on the user.</p></div>
 : <div xml:lang="cs"><p>Obslužná funkce obsahu dokumentu
 : (<code>dapi:table-of-contents</code>, u edice ~2,5 s); cachuje se jednou pro všechny
 : čtenáře, obsah na uživateli nezávisí.</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @return <span xml:lang="en">the table of contents (HTML)</span> <span xml:lang="cs">obsah (HTML)</span>
 :)
declare function pc:toc($request as map(*)) {
    if (pc:is-reader()) then
        pc:cached($request, dapi:table-of-contents#1, true())
    else
        pc:deny(false())
};

(:~
 : <div xml:lang="en"><p>Handler of the popover of a register entry
 : (<code>bm:entity-popup</code>); cached once for all readers. The browser may keep the
 : answer for 10 minutes (<code>private</code>: not in shared caches, the content needs a
 : login): <code>pb-popover</code> fetches its remote content again each time it is
 : shown.</p></div>
 : <div xml:lang="cs"><p>Obslužná funkce popoveru záznamu rejstříku
 : (<code>bm:entity-popup</code>); cachuje se jednou pro všechny čtenáře. Prohlížeč smí
 : odpověď držet 10 minut (<code>private</code>: ne ve sdílených cache, obsah vyžaduje
 : přihlášení): <code>pb-popover</code> načítá vzdálený obsah znovu při každém
 : zobrazení.</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @return <span xml:lang="en">the content of the popover (HTML)</span> <span xml:lang="cs">obsah popoveru (HTML)</span>
 :)
declare function pc:entity-popup($request as map(*)) {
    if (pc:is-reader()) then (
        response:set-header("Cache-Control", "private, max-age=600"),
        pc:cached($request, bm:entity-popup#1, true())
    ) else
        pc:deny(false())
};

(:~
 : <div xml:lang="en"><p>Access check of an HTML page before the cache: a reader
 : (<code>pc:is-reader</code>) or anybody on a public page gets the page through
 : <code>pc:cached#3</code>; others are redirected (<code>pc:deny</code>). The check
 : comes first, so a page cached for a reader never reaches an anonymous user.</p></div>
 : <div xml:lang="cs"><p>Kontrola přístupu k HTML stránce před cache: čtenář
 : (<code>pc:is-reader</code>) nebo kdokoli na veřejné stránce dostane stránku přes
 : <code>pc:cached#3</code>; ostatní jsou přesměrováni (<code>pc:deny</code>). Kontrola
 : je první, takže stránka uložená pro čtenáře se k anonymnímu uživateli nikdy
 : nedostane.</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @param $render <span xml:lang="en">the handler of the profile</span> <span xml:lang="cs">obslužná funkce profilu</span>
 : @param $public <span xml:lang="en">true: the page is open to everybody</span> <span xml:lang="cs">true: stránka je přístupná všem</span>
 : @return <span xml:lang="en">the page, or the answer of <code>pc:deny</code></span> <span xml:lang="cs">stránka, nebo odpověď <code>pc:deny</code></span>
 :)
declare function pc:guarded($request as map(*), $render as function(map(*)) as item()*,
    $public as xs:boolean) {
    if ($public or pc:is-reader()) then
        pc:cached($request, $render, false())
    else
        pc:deny(true())
};

(:~
 : <div xml:lang="en"><p>True if the logged in user may read the edition: a member of
 : <code>$pc:READERS</code> or a DBA. The data are readable only for them
 : (<code>src/xquery/set-data-permissions.xq</code>).</p></div>
 : <div xml:lang="cs"><p>True, pokud přihlášený uživatel smí číst edici: člen
 : <code>$pc:READERS</code> nebo DBA. Jen pro ně jsou data čitelná
 : (<code>src/xquery/set-data-permissions.xq</code>).</p></div>
 : @return <span xml:lang="en">whether the user is a reader</span> <span xml:lang="cs">zda je uživatel čtenář</span>
 :)
declare function pc:is-reader() as xs:boolean {
    let $user := sm:id()/sm:id/sm:real
    return
        $user/sm:groups/sm:group = $pc:READERS or sm:is-dba(string($user/sm:username))
};

(:~
 : <div xml:lang="en"><p>Answer for a user who may not read: an HTML page is redirected
 : (302) to the public start page with the requested path in the fragment
 : (<code>index.html#login=/people/…</code>, <code>pc:return-path</code>); there
 : <code>resources/scripts/balbin.js</code> opens the login dialog of <code>pb-login</code>
 : with a notice and returns to the path after the login. The fragment does not reach the
 : server, so the page cache keeps one start page. A fragment for the page (table of
 : contents, popover) gets 401.</p></div>
 : <div xml:lang="cs"><p>Odpověď pro uživatele, který nesmí číst: HTML stránka se
 : přesměruje (302) na veřejnou úvodní stránku s požadovanou cestou ve fragmentu
 : (<code>index.html#login=/people/…</code>, <code>pc:return-path</code>); tam
 : <code>resources/scripts/balbin.js</code> otevře přihlašovací dialog <code>pb-login</code>
 : s upozorněním a po přihlášení se na cestu vrátí. Fragment se na server nedostane, takže
 : cache stránek drží jedinou úvodní stránku. Fragment pro stránku (obsah, popover)
 : dostane 401.</p></div>
 : @param $page <span xml:lang="en">true: an HTML page, false: a fragment</span> <span xml:lang="cs">true: HTML stránka, false: fragment</span>
 : @return <span xml:lang="en">the response of roaster</span> <span xml:lang="cs">odpověď roasteru</span>
 :)
declare function pc:deny($page as xs:boolean) {
    response:set-header("X-Page-Cache", "denied"),
    if ($page) then
        roaster:response(302, "text/plain", "login required",
            map { "Location": $config:context-path || "/" || $pc:PUBLIC-PAGES[1] || ".html#login="
                || encode-for-uri(pc:return-path()) })
    else
        roaster:response(401, "text/plain", "login required")
};

(:~
 : <div xml:lang="en"><p>Path of the request relative to the app, with the query string,
 : e.g. <code>/people/wikidata-Q868</code>. Relative, because behind a proxy the URI seen by
 : eXist-db differs from the one of the browser; the browser puts it after the root of the
 : app.</p></div>
 : <div xml:lang="cs"><p>Cesta požadavku relativní k aplikaci, s query stringem, např.
 : <code>/people/wikidata-Q868</code>. Relativní proto, že za proxy se URI viděné eXist-db
 : liší od URI prohlížeče; prohlížeč ji připojí ke kořeni aplikace.</p></div>
 : @return <span xml:lang="en">the path</span> <span xml:lang="cs">cesta</span>
 :)
declare %private function pc:return-path() as xs:string {
    let $app := "/" || tokenize($config:app-root, "/")[last()]
    let $uri := request:get-uri()
    let $path := if (contains($uri, $app || "/")) then substring-after($uri, $app) else "/"
    let $query := request:get-query-string()
    return
        $path || (if ($query) then "?" || $query else ())
};

(:~
 : <div xml:lang="en"><p>Returns the cached page for the request, or renders it with
 : <code>$render</code> and caches it. Errors of <code>$render</code> pass through and
 : are not cached; nor is a result that is not one document (e.g. a response map) or
 : does not parse back.</p></div>
 : <div xml:lang="cs"><p>Vrátí stránku pro požadavek z cache, nebo ji vykreslí funkcí
 : <code>$render</code> a uloží. Chyby <code>$render</code> projdou beze změny a necachují
 : se; stejně tak výsledek, který není jedním dokumentem (např. mapa odpovědi) nebo se
 : nedá znovu parsovat.</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @param $render <span xml:lang="en">the handler of the profile</span> <span xml:lang="cs">obslužná funkce profilu</span>
 : @param $any-user <span xml:lang="en">true: one entry for all users (content that does not depend on the user); false: one entry per set of groups of the user (<code>pc:key</code>)</span> <span xml:lang="cs">true: jeden záznam pro všechny uživatele (obsah nezávislý na uživateli); false: záznam pro každou množinu skupin uživatele (<code>pc:key</code>)</span>
 : @return <span xml:lang="en">the page</span> <span xml:lang="cs">stránka</span>
 :)
declare function pc:cached($request as map(*), $render as function(map(*)) as item()*,
    $any-user as xs:boolean) {
    if (not(pc:cacheable())) then (
        response:set-header("X-Page-Cache", "bypass"),
        $render($request)
    ) else
        let $key := pc:key($request, $any-user)
        let $hit := cache:get($pc:NAME, $key)
        return
            if (exists($hit)) then (
                response:set-header("X-Page-Cache", "hit"),
                parse-xml($hit)
            ) else
                let $result := $render($request)
                let $serialized :=
                    if ($result instance of node()+ and count($result[. instance of element()]) = 1) then
                        let $string := serialize($result)
                        return
                            try { parse-xml($string) ! $string } catch * { () }
                    else
                        ()
                return (
                    if (exists($serialized)) then (
                        pc:ensure-cache(),
                        cache:put($pc:NAME, $key, $serialized) ! ()
                    ) else
                        (),
                    response:set-header("X-Page-Cache", "miss"),
                    $result
                )
};

(:~
 : <div xml:lang="en"><p>True for a GET request; other methods are never cached.</p></div>
 : <div xml:lang="cs"><p>True pro požadavek GET; jiné metody se nikdy necachují.</p></div>
 : @return <span xml:lang="en">whether the page may be cached</span> <span xml:lang="cs">zda se stránka smí cachovat</span>
 :)
declare %private function pc:cacheable() as xs:boolean {
    request:get-method() = "GET"
};

(:~
 : <div xml:lang="en"><p>Key of the page: stamp, URI, query string, language, context
 : path, and unless <code>$any-user</code> the sorted groups of the user. Users with the
 : same groups share the pages: what a page shows to a user depends on the groups
 : (permissions of the data, <code>sm:has-access</code> in browse.xqm), not on the name.
 : The anonymous user (group guest) thus never gets a page rendered for a reader.</p></div>
 : <div xml:lang="cs"><p>Klíč stránky: razítko, URI, query string, jazyk, kontextová cesta
 : a není-li <code>$any-user</code>, seřazené skupiny uživatele. Uživatelé se stejnými
 : skupinami sdílejí stránky: co stránka uživateli ukáže, závisí na skupinách (práva dat,
 : <code>sm:has-access</code> v browse.xqm), ne na jménu. Anonymní uživatel (skupina guest)
 : tak nikdy nedostane stránku vykreslenou pro čtenáře.</p></div>
 : @param $request <span xml:lang="en">the request map of roaster</span> <span xml:lang="cs">mapa požadavku z roasteru</span>
 : @param $any-user <span xml:lang="en">true: without the groups of the user</span> <span xml:lang="cs">true: bez skupin uživatele</span>
 : @return <span xml:lang="en">the key</span> <span xml:lang="cs">klíč</span>
 :)
declare %private function pc:key($request as map(*), $any-user as xs:boolean) as xs:string {
    string-join((
        pc:stamp(),
        request:get-uri(),
        request:get-query-string(),
        page:resolve-language(vapi:load-config-json($request)),
        $config:context-path,
        if ($any-user) then
            "*"
        else
            string-join(sort(sm:id()/sm:id/sm:real/sm:groups/sm:group/string()), ",")
    ), "|")
};

(:~
 : <div xml:lang="en"><p>Latest modification of the resources of <code>$pc:WATCHED</code>
 : and of <code>context.json</code> of the app (~10 ms). A new upload of the data or
 : reinstallation of a package changes it, so old pages are never served; they drop out of
 : the cache by <code>$pc:MAX-PAGES</code>. Removing a resource does not change it.</p></div>
 : <div xml:lang="cs"><p>Poslední změna zdrojů v <code>$pc:WATCHED</code> a souboru
 : <code>context.json</code> aplikace (~10 ms). Nové nahrání dat nebo přeinstalace balíčku
 : ji změní, takže staré stránky se nikdy nevrátí; z cache vypadnou podle
 : <code>$pc:MAX-PAGES</code>. Odstranění zdroje ji nezmění.</p></div>
 : @return <span xml:lang="en">the stamp</span> <span xml:lang="cs">razítko</span>
 :)
declare function pc:stamp() as xs:string {
    string(max((
        for $collection in $pc:WATCHED return pc:modified($collection),
        xmldb:last-modified($config:app-root, "context.json")
    )))
};

(:~
 : <div xml:lang="en"><p>Modification times of the resources of a collection and its
 : subcollections.</p></div>
 : <div xml:lang="cs"><p>Časy změn zdrojů kolekce a jejích podkolekcí.</p></div>
 : @param $collection <span xml:lang="en">path of the collection</span> <span xml:lang="cs">cesta ke kolekci</span>
 : @return <span xml:lang="en">the times (empty for a missing collection or one the user may not read, e.g. the data for guest)</span> <span xml:lang="cs">časy (prázdné pro chybějící kolekci nebo kolekci, kterou uživatel nesmí číst, např. data pro guest)</span>
 :)
declare %private function pc:modified($collection as xs:string) as xs:dateTime* {
    if (xmldb:collection-available($collection)
        and sm:has-access(xs:anyURI($collection), "r-x")) then (
        for $resource in xmldb:get-child-resources($collection)
        return xmldb:last-modified($collection, $resource),
        for $child in xmldb:get-child-collections($collection)
        return pc:modified($collection || "/" || $child)
    ) else
        ()
};

(:~
 : <div xml:lang="en"><p>Creates the cache with its size limit unless it exists
 : (<code>cache:put</code> would create it without the limit).</p></div>
 : <div xml:lang="cs"><p>Vytvoří cache s omezením velikosti, pokud neexistuje
 : (<code>cache:put</code> by ji vytvořil bez omezení).</p></div>
 : @return <span xml:lang="en">empty</span> <span xml:lang="cs">prázdná sekvence</span>
 :)
declare %private function pc:ensure-cache() as empty-sequence() {
    if (cache:names() = $pc:NAME) then
        ()
    else
        cache:create($pc:NAME, map { "maximumSize": $pc:MAX-PAGES }) ! ()
};
