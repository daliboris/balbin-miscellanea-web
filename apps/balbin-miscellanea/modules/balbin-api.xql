xquery version "3.1";

(:~
 : <div xml:lang="en">
 :   <p>Lists of the registers for <code>pb-split-list</code> (<code>modules/register-list.xqm</code>):
 :   noble houses (<code>tei:personGrp</code>) and organizations (<code>tei:org</code>), which
 :   the registers profile of Jinks lacks, and persons and places, whose lists of the profile
 :   they replace (letters of the Czech alphabet, speed). The pages themselves use
 :   <code>vapi:html</code> and <code>rview:detail-html</code> (see <code>balbin-api.json</code>).</p>
 :   <p>Entries are found in all register files below <code>$config:register-root</code> by
 :   element name, not by the xml:id of the register file (organizations.xml carries the id
 :   of the noble houses file, docs/gotchas.md).</p>
 : </div>
 : <div xml:lang="cs">
 :   <p>Seznamy rejstříků pro <code>pb-split-list</code> (<code>modules/register-list.xqm</code>):
 :   šlechtické rody (<code>tei:personGrp</code>) a organizace (<code>tei:org</code>), které
 :   profil registers z Jinks nemá, a osoby a místa, jejichž seznamy profilu nahrazují
 :   (písmena české abecedy, rychlost). Samotné stránky používají <code>vapi:html</code>
 :   a <code>rview:detail-html</code> (viz <code>balbin-api.json</code>).</p>
 :   <p>Záznamy se hledají ve všech souborech rejstříků pod <code>$config:register-root</code>
 :   podle názvu prvku, ne podle xml:id souboru rejstříku (organizations.xml nese id souboru
 :   rodů, docs/gotchas.md).</p>
 : </div>
 :)
module namespace bm="https://balbin-miscellanea.example.org/ns/api";

import module namespace roaster="http://e-editiones.org/roaster";
import module namespace config="http://www.tei-c.org/tei-simple/config" at "config.xqm";
import module namespace rl="https://balbin-miscellanea.example.org/ns/register-list" at "register-list.xqm";
import module namespace pm-config="http://www.tei-c.org/tei-simple/pm-config" at "pm-config.xql";

declare namespace tei="http://www.tei-c.org/ns/1.0";

(:~
 : <div xml:lang="en"><p>Language of the collation of the register lists: order of the
 : entries and letters. It must equal the language of <code>nav:register-initial</code>
 : in <code>collection.xconf</code> of the data package <code>balbin-miscellanea-data</code>, which files the entries under the letters.</p></div>
 : <div xml:lang="cs"><p>Jazyk kolace seznamů rejstříků: pořadí záznamů a písmen. Musí se
 : shodovat s jazykem <code>nav:register-initial</code> v <code>collection.xconf</code> datového balíčku <code>balbin-miscellanea-data</code>,
 : který řadí záznamy pod písmena.</p></div>
 :)
declare variable $bm:REGISTER-LANGUAGE := 'cs';

(:~
 : <div xml:lang="en"><p>Persons for pb-split-list; replaces <code>rview:people-categories</code>
 : of the registers profile (see <code>modules/register-list.xqm</code>).</p></div>
 : <div xml:lang="cs"><p>Osoby pro pb-split-list; nahrazuje <code>rview:people-categories</code>
 : profilu registers (viz <code>modules/register-list.xqm</code>).</p></div>
 : @param $request <span xml:lang="en">roaster request; parameters category, limit, search, odd, description</span> <span xml:lang="cs">požadavek roasteru; parametry category, limit, search, odd, description</span>
 : @return <span xml:lang="en">map with items (HTML of the entries) and categories (letters with counts)</span> <span xml:lang="cs">mapa s items (HTML záznamů) a categories (písmena s počty)</span>
 :)
declare function bm:people($request as map(*)) as map(*) {
    bm:list($request, function($search as xs:string?) {
        collection($config:register-root)//tei:person[ft:query(., bm:name-query($search))]
    }, function($entry as element()) {
        bm:name($entry/tei:persName)
    })
};

(:~
 : <div xml:lang="en"><p>Noble houses for pb-split-list.</p></div>
 : <div xml:lang="cs"><p>Šlechtické rody pro pb-split-list.</p></div>
 : @param $request <span xml:lang="en">roaster request; parameters category, limit, search, odd, description</span> <span xml:lang="cs">požadavek roasteru; parametry category, limit, search, odd, description</span>
 : @return <span xml:lang="en">map with items (HTML of the entries) and categories (letters with counts)</span> <span xml:lang="cs">mapa s items (HTML záznamů) a categories (písmena s počty)</span>
 :)
declare function bm:noble-houses($request as map(*)) as map(*) {
    bm:list($request, function($search as xs:string?) {
        collection($config:register-root)//tei:personGrp[ft:query(., bm:name-query($search))]
    }, function($entry as element()) {
        bm:name($entry/tei:persName)
    })
};

(:~
 : <div xml:lang="en"><p>Places for pb-split-list; replaces <code>rview:places</code> of the
 : registers profile.</p></div>
 : <div xml:lang="cs"><p>Místa pro pb-split-list; nahrazuje <code>rview:places</code> profilu
 : registers.</p></div>
 : @param $request <span xml:lang="en">roaster request; parameters category, limit, search, odd, description</span> <span xml:lang="cs">požadavek roasteru; parametry category, limit, search, odd, description</span>
 : @return <span xml:lang="en">map with items (HTML of the entries) and categories (letters with counts)</span> <span xml:lang="cs">mapa s items (HTML záznamů) a categories (písmena s počty)</span>
 :)
declare function bm:places($request as map(*)) as map(*) {
    bm:list($request, function($search as xs:string?) {
        collection($config:register-root)//tei:place[ft:query(., bm:name-query($search))]
    }, function($entry as element()) {
        bm:name($entry/tei:placeName)
    })
};

(:~
 : <div xml:lang="en"><p>Organizations for pb-split-list.</p></div>
 : <div xml:lang="cs"><p>Organizace pro pb-split-list.</p></div>
 : @param $request <span xml:lang="en">roaster request; parameters category, limit, search, odd, description</span> <span xml:lang="cs">požadavek roasteru; parametry category, limit, search, odd, description</span>
 : @return <span xml:lang="en">map with items (HTML of the entries) and categories (letters with counts)</span> <span xml:lang="cs">mapa s items (HTML záznamů) a categories (písmena s počty)</span>
 :)
declare function bm:organizations($request as map(*)) as map(*) {
    bm:list($request, function($search as xs:string?) {
        collection($config:register-root)//tei:org[ft:query(., bm:name-query($search))]
    }, function($entry as element()) {
        bm:name($entry/tei:orgName)
    })
};

(:~
 : <div xml:lang="en"><p>Registers by the element of their entries: path of the register
 : pages (<code>…/&lt;path&gt;/&lt;xml:id&gt;</code>) and the function of the name used for
 : the entries (all of them) and their name elements, the same as in the list functions
 : above.</p></div>
 : <div xml:lang="cs"><p>Rejstříky podle prvku jejich záznamů: cesta stránek rejstříku
 : (<code>…/&lt;cesta&gt;/&lt;xml:id&gt;</code>), funkce vracející záznamy (všechny) a jejich
 : prvky se jmény, stejné jako ve funkcích seznamů výše.</p></div>
 :)
declare variable $bm:REGISTERS := map {
    "person": map {
        "path": "people",
        "entries": function() { collection($config:register-root)//tei:person },
        "names": function($e) { $e/tei:persName }
    },
    "personGrp": map {
        "path": "noble-houses",
        "entries": function() { collection($config:register-root)//tei:personGrp },
        "names": function($e) { $e/tei:persName }
    },
    "place": map {
        "path": "places",
        "entries": function() { collection($config:register-root)//tei:place },
        "names": function($e) { $e/tei:placeName }
    },
    "org": map {
        "path": "organizations",
        "entries": function() { collection($config:register-root)//tei:org },
        "names": function($e) { $e/tei:orgName }
    }
};

(:~
 : <div xml:lang="en"><p>The previous and the next entry of a register entry in the order of
 : the list of all its entries (<code>rl:neighbours</code>), for the buttons on the register
 : page (<code>templates/balbin-blocks.html</code>, block <code>toolbar</code>).</p></div>
 : <div xml:lang="cs"><p>Předchozí a následující záznam rejstříku v pořadí seznamu všech
 : jeho záznamů (<code>rl:neighbours</code>), pro tlačítka na stránce záznamu
 : (<code>templates/balbin-blocks.html</code>, blok <code>toolbar</code>).</p></div>
 : @param $entry <span xml:lang="en">the entry (tei:person, tei:personGrp, tei:place, tei:org)</span> <span xml:lang="cs">záznam (tei:person, tei:personGrp, tei:place, tei:org)</span>
 : @return <span xml:lang="en">map with previous and next, each a map with id, name and path (path of the register page relative to the app, e.g. people/&lt;id&gt;), or empty; empty for another element</span> <span xml:lang="cs">mapa s previous a next, každý mapa s id, name a path (cesta stránky záznamu relativně k aplikaci, např. people/&lt;id&gt;), nebo prázdný; pro jiný prvek prázdná sekvence</span>
 :)
declare function bm:neighbours($entry as element()?) as map(*)? {
    let $register := if ($entry instance of element(tei:person) or $entry instance of element(tei:personGrp)
        or $entry instance of element(tei:place) or $entry instance of element(tei:org))
        then $bm:REGISTERS(local-name($entry)) else ()
    where exists($register)
    let $neighbours := rl:neighbours($register?entries(), $entry,
        function($e) { bm:name($register?names($e)) }, $bm:REGISTER-LANGUAGE)
    return
        map:merge(
            for $key in ('previous', 'next')
            for $e in $neighbours($key)
            return
                map:entry($key, map {
                    "id": string($e/@xml:id),
                    "name": normalize-space(bm:display-name($register?names($e))),
                    "path": $register?path || '/' || encode-for-uri($e/@xml:id)
                })
        )
};

(:~
 : <div xml:lang="en"><p>Name of an entry shown on the pages: <code>@type='header'</code>, then
 : <code>@type='main'</code>, then the first name (as the heading of the register page,
 : balbin.odd).</p></div>
 : <div xml:lang="cs"><p>Jméno záznamu zobrazované na stránkách: <code>@type='header'</code>,
 : pak <code>@type='main'</code>, pak první jméno (jako nadpis stránky záznamu,
 : balbin.odd).</p></div>
 : @param $names <span xml:lang="en">the name elements of the entry</span> <span xml:lang="cs">prvky se jmény záznamu</span>
 : @return <span xml:lang="en">the name</span> <span xml:lang="cs">jméno</span>
 :)
declare function bm:display-name($names as element()*) as xs:string {
    string(head(($names[@type = 'header'], $names[@type = 'main'], $names)))
};

(:~
 : <div xml:lang="en"><p>List of a register by <code>rl:list</code> in the language of the
 : registers. Entries are found in all register files below
 : <code>$config:register-root</code> by element name.</p></div>
 : <div xml:lang="cs"><p>Seznam rejstříku pomocí <code>rl:list</code> v jazyce rejstříků.
 : Záznamy se hledají ve všech souborech rejstříků pod <code>$config:register-root</code>
 : podle názvu prvku.</p></div>
 : @param $request <span xml:lang="en">roaster request</span> <span xml:lang="cs">požadavek roasteru</span>
 : @param $select <span xml:lang="en">function returning the entries (ft:query results) for an optional search string</span> <span xml:lang="cs">funkce, která vrací záznamy (výsledky ft:query) pro nepovinný hledaný řetězec</span>
 : @param $label <span xml:lang="en">function returning the name used for sorting</span> <span xml:lang="cs">funkce, která vrací jméno pro řazení</span>
 : @return <span xml:lang="en">map with items and categories</span> <span xml:lang="cs">mapa s items a categories</span>
 :)
declare %private function bm:list($request as map(*), $select as function(*), $label as function(*)) as map(*) {
    rl:list($request, $select, $label, map { "lang": $bm:REGISTER-LANGUAGE })
};

(:~
 : <div xml:lang="en"><p>Lucene query for the search string: names starting with it; empty
 : (all indexed entries, with facets) without a search string.</p></div>
 : <div xml:lang="cs"><p>Dotaz Lucene pro hledaný řetězec: jména, která jím začínají; bez
 : hledaného řetězce prázdný (všechny indexované záznamy, s fasetami).</p></div>
 : @param $search <span xml:lang="en">the search string</span> <span xml:lang="cs">hledaný řetězec</span>
 : @return <span xml:lang="en">the query or empty</span> <span xml:lang="cs">dotaz nebo prázdná sekvence</span>
 :)
declare %private function bm:name-query($search as xs:string?) as xs:string? {
    if ($search) then 'name:(' || $search || '*)' else ()
};

(:~
 : <div xml:lang="en"><p>Name of an entry used for sorting: <code>@type='sort'</code>, then
 : <code>@type='header'</code>, then <code>@type='main'</code>, then the first name (as <code>idx:register-initial</code>).</p></div>
 : <div xml:lang="cs"><p>Jméno záznamu pro řazení: <code>@type='sort'</code>, pak
 : <code>@type='header'</code>, pak <code>@type='main'</code>, pak první jméno (jako <code>idx:register-initial</code>).</p></div>
 : @param $names <span xml:lang="en">the name elements of the entry</span> <span xml:lang="cs">prvky se jmény záznamu</span>
 : @return <span xml:lang="en">the name</span> <span xml:lang="cs">jméno</span>
 :)
declare function bm:name($names as element()*) as xs:string {
    string(head(($names[@type = 'sort'], $names[@type = 'header'], $names[@type = 'main'], $names)))
};

(:~
 : <div xml:lang="en"><p>IIIF Presentation 2 manifest of one witness of the facsimile for
 : <code>pb-tify</code> (Tify 0.28 reads Presentation 2 only). Built from the
 : <code>tei:facsimile</code> of the witness in the document: one canvas per
 : <code>tei:surface</code> (its online graphic: image service in <code>@corresp</code>,
 : <code>@width</code>, <code>@height</code>), no request to the image servers. The position of
 : the canvas equals the position of the surface, which <code>balbin.odd</code> gives
 : <code>pb-facs-link</code> as <code>order</code>. The <code>rendering</code> of a canvas
 : points to the page in the text (<code>?id=</code> of its <code>tei:pb</code>), so that
 : paging in the viewer moves the text. <code>startCanvas</code> is the canvas of the first page of
 : the text: without it Tify starts at canvas 1, switches to the page of the text at once and
 : the request for canvas 1 fails ("Error loading info file for page 1").</p></div>
 : <div xml:lang="cs"><p>Manifest IIIF Presentation 2 jednoho exempláře faksimile pro
 : <code>pb-tify</code> (Tify 0.28 čte jen Presentation 2). Sestaví se z
 : <code>tei:facsimile</code> exempláře v dokumentu: jedno plátno na <code>tei:surface</code>
 : (jeho online grafika: obrazová služba v <code>@corresp</code>, <code>@width</code>,
 : <code>@height</code>), bez dotazu na obrazové servery. Pořadí plátna je pořadí plochy,
 : které <code>balbin.odd</code> předává <code>pb-facs-link</code> jako <code>order</code>.
 : <code>rendering</code> plátna odkazuje na stránku textu (<code>?id=</code> jejího
 : <code>tei:pb</code>), takže listování v prohlížeči posouvá text. <code>startCanvas</code> je plátno
 : první strany textu: bez něj Tify začne plátnem 1, hned přepne na stranu textu a požadavek
 : na plátno 1 selže („Error loading info file for page 1“).</p></div>
 : @param $request <span xml:lang="en">roaster request; parameters witness (ONB, NKP) and path (document)</span> <span xml:lang="cs">požadavek roasteru; parametry witness (ONB, NKP) a path (dokument)</span>
 : @return <span xml:lang="en">the manifest; HTTP 404 for an unknown document or witness</span> <span xml:lang="cs">manifest; HTTP 404 pro neznámý dokument nebo exemplář</span>
 :)
declare function bm:manifest($request as map(*)) {
    let $witness := $request?parameters?witness
    let $path := $request?parameters?path
    let $doc := root(config:get-document($path))
    (: graphic ids referenced per witness by the pb: WITNESS:graphic-id :)
    let $pbs := $doc//tei:pb[@facs]
    let $tokens := for $pb in $pbs return tokenize($pb/@facs, '\s+')[starts-with(., $witness || ':')]
    let $facsimile := head($doc/id(substring-after(head($tokens), ':'))/ancestor::tei:facsimile[1])
    return
        if (empty($facsimile)) then
            roaster:response(404, "application/json", map { "error": "unknown document or witness" })
        else
            let $base := bm:link('api/manifest/' || encode-for-uri($witness) || '/' || encode-for-uri($path))
            (: surface id -> id of the pb pointing to one of its graphics :)
            let $pages := map:merge(
                for $pb in $pbs
                for $token in tokenize($pb/@facs, '\s+')[starts-with(., $witness || ':')]
                let $surface := $doc/id(substring-after($token, ':'))/ancestor::tei:surface[1]
                where exists($surface) and $pb/@xml:id
                return map:entry(string($surface/@xml:id), string($pb/@xml:id)),
                map { "duplicates": "use-first" })
            let $canvases :=
                for $surface in $facsimile//tei:surface
                let $graphic := head(($surface/tei:graphic[@type = 'online'], $surface/tei:graphic[@corresp]))
                let $service := string($graphic/@corresp)
                let $width := xs:integer(replace($graphic/@width, '\D', ''))
                let $height := xs:integer(replace($graphic/@height, '\D', ''))
                let $id := $base || '/canvas/' || $surface/@xml:id
                let $page := $pages($surface/@xml:id)
                where $service
                return map:merge((
                    map {
                        "@id": $id,
                        "@type": "sc:Canvas",
                        "label": string($surface/@n),
                        "width": $width,
                        "height": $height,
                        "images": [
                            map {
                                "@type": "oa:Annotation",
                                "motivation": "sc:painting",
                                "on": $id,
                                "resource": map {
                                    "@id": $service || "/full/max/0/default.jpg",
                                    "@type": "dctypes:Image",
                                    "format": "image/jpeg",
                                    "width": $width,
                                    "height": $height,
                                    "service": map {
                                        "@context":
                                            if (contains($service, '/v3/')) then "http://iiif.io/api/image/3/context.json"
                                            else "http://iiif.io/api/image/2/context.json",
                                        "@id": $service,
                                        "profile": "http://iiif.io/api/image/2/level1.json"
                                    }
                                }
                            }
                        ]
                    },
                    if ($page) then
                        map { "rendering": [ map {
                            "@id": bm:link(encode-for-uri($path)) || "?id=" || encode-for-uri($page),
                            "format": "text/html",
                            "label": "Text"
                        } ] }
                    else ()
                ))
            return map {
                "@context": "http://iiif.io/api/presentation/2/context.json",
                "@id": $base,
                "@type": "sc:Manifest",
                "label": $witness || ': ' || normalize-space(head($doc//tei:titleStmt/tei:title)),
                "related": string($facsimile/@corresp),
                "sequences": [ map:merge((
                    map { "@type": "sc:Sequence", "canvases": array { $canvases } },
                    (: first page of the text, where Tify starts :)
                    let $start := $doc/id(substring-after(head($tokens), ':'))/ancestor::tei:surface[1]
                    return if ($start) then map { "startCanvas": $base || '/canvas/' || $start/@xml:id } else ()
                )) ]
            }
};

(:~
 : <div xml:lang="en"><p>Witnesses of the facsimile a document has (<code>@n</code> of the
 : <code>tei:facsimile</code> of each witness), in the fixed order ONB, NKP; for the items of
 : the witness switch (<code>templates/balbin-blocks.html</code>, block <code>toolbar</code>).
 : The same rule chooses the default witness in <code>balbin.odd</code> (model of
 : <code>pb</code>).</p></div>
 : <div xml:lang="cs"><p>Exempláře faksimile, které dokument má (<code>@n</code> prvku
 : <code>tei:facsimile</code> každého exempláře), v pevném pořadí ONB, NKP; pro položky
 : přepínače exempláře (<code>templates/balbin-blocks.html</code>, blok <code>toolbar</code>).
 : Stejné pravidlo volí výchozí exemplář v <code>balbin.odd</code> (model prvku
 : <code>pb</code>).</p></div>
 : @param $doc <span xml:lang="en">the document (any node of it)</span> <span xml:lang="cs">dokument (kterýkoli jeho uzel)</span>
 : @return <span xml:lang="en">the witnesses (ONB, NKP), empty for a document without facsimile</span> <span xml:lang="cs">exempláře (ONB, NKP), prázdná sekvence pro dokument bez faksimile</span>
 :)
declare function bm:witnesses($doc as node()?) as xs:string* {
    let $present := root($doc)/tei:TEI/tei:facsimile/tei:facsimile/@n
    return ('ONB', 'NKP')[. = $present]
};

(:~
 : <div xml:lang="en"><p>Absolute URL of a path in the app (manifests require absolute ids).</p></div>
 : <div xml:lang="cs"><p>Absolutní URL cesty v aplikaci (manifesty vyžadují absolutní id).</p></div>
 : @param $relpath <span xml:lang="en">path relative to the app root</span> <span xml:lang="cs">cesta relativní ke kořeni aplikace</span>
 : @return <span xml:lang="en">the absolute URL</span> <span xml:lang="cs">absolutní URL</span>
 :)
declare %private function bm:link($relpath as xs:string) as xs:string {
    let $port := request:get-server-port()
    return
        request:get-scheme() || "://" || request:get-server-name()
        || (if ($port = (80, 443)) then () else ":" || $port)
        || replace($config:context-path || "/" || $relpath, "/+", "/")
};

(:~
 : <div xml:lang="en"><p>Content of the popover of a reference in the text: the register
 : entry rendered by the ODD, as it was embedded in every reference before. The references
 : (<code>persName</code>, <code>placeName</code>, <code>orgName</code> in
 : <code>balbin.odd</code>) load it only when the popover is shown (<code>remote</code> of
 : <code>pb-popover</code>); embedding it in each of the ~500 references of a long chapter
 : made rendering the chapter about a third slower and its HTML about twice as large. Served
 : through the page cache by <code>pc:entity-popup</code> (route in
 : <code>page-cache.json</code>).</p></div>
 : <div xml:lang="cs"><p>Obsah popoveru odkazu v textu: záznam rejstříku vykreslený ODD,
 : jak byl dříve vložen do každého odkazu. Odkazy (<code>persName</code>,
 : <code>placeName</code>, <code>orgName</code> v <code>balbin.odd</code>) ho načítají až při
 : zobrazení popoveru (<code>remote</code> u <code>pb-popover</code>); vložení do každého
 : z ~500 odkazů dlouhé kapitoly zpomalovalo její vykreslení asi o třetinu a HTML zhruba
 : zdvojnásobilo. Obsluhuje se přes cache stránek funkcí <code>pc:entity-popup</code> (trasa
 : v <code>page-cache.json</code>).</p></div>
 : @param $request <span xml:lang="en">roaster request; parameter key (xml:id of the entry)</span> <span xml:lang="cs">požadavek roasteru; parametr key (xml:id záznamu)</span>
 : @return <span xml:lang="en">div.entity-popup with the entry; HTTP 404 for an unknown key</span> <span xml:lang="cs">div.entity-popup se záznamem; HTTP 404 pro neznámý klíč</span>
 :)
declare function bm:entity-popup($request as map(*)) {
    let $entry := head(collection($config:register-root)/id($request?parameters?key))
    return
        if (empty($entry)) then
            roaster:response(404, "text/html", <div class="entity-popup"/>)
        else
            <div class="entity-popup">{
                $pm-config:web-transform($entry, map {
                    "root": $entry,
                    "context-path": $config:context-path,
                    "webcomponents": 7
                }, $config:default-odd)
            }</div>
};
