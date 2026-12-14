xquery version "3.1";

module namespace idx="http://teipublisher.com/index";

declare namespace tei="http://www.tei-c.org/ns/1.0";
declare namespace dbk="http://docbook.org/ns/docbook";

declare variable $idx:app-root :=
    let $rawPath := system:get-module-load-path()
    return
        (: strip the xmldb: part :)
        if (starts-with($rawPath, "xmldb:exist://")) then
            if (starts-with($rawPath, "xmldb:exist://embedded-eXist-server")) then
                substring($rawPath, 36)
            else
                substring($rawPath, 15)
        else
            $rawPath
    ;

(:~
 : Helper function called from collection.xconf to create index fields and facets.
 : This module needs to be loaded before collection.xconf starts indexing documents
 : and therefore should reside in the root of the app.
 :)
declare function idx:get-metadata($root as element(), $field as xs:string) {
    let $header := $root/tei:teiHeader
    return
        switch ($field)
            case "title" return
                string-join((
                    $header//tei:msDesc/tei:head, $header//tei:titleStmt/tei:title[@type = 'main'],
                    $header//tei:titleStmt/tei:title,
                    $root/dbk:info/dbk:title,
                    root($root)//article-meta/title-group/article-title,
                    root($root)//article-meta/title-group/subtitle
                ), " - ")
            case "author" return (
                $header//tei:correspDesc/tei:correspAction/tei:persName,
                $header//tei:titleStmt/tei:author,
                $root/dbk:info/dbk:author,
                root($root)//article-meta/contrib-group/contrib/name
            )
            case "language" return
                head((
                    $header//tei:langUsage/tei:language/@ident,
                    $root/@xml:lang,
                    $header/@xml:lang,
                    root($root)/*/@xml:lang
                ))
            case "date" return head((
                $header//tei:correspDesc/tei:correspAction/tei:date/@when,
                $header//tei:sourceDesc/(tei:bibl|tei:biblFull)/tei:publicationStmt/tei:date,
                $header//tei:sourceDesc/(tei:bibl|tei:biblFull)/tei:date/@when,
                $header//tei:fileDesc/tei:editionStmt/tei:edition/tei:date,
                $header//tei:publicationStmt/tei:date
            ))
            case "genre" return (
                idx:get-genre($header),
                root($root)//dbk:info/dbk:keywordset[@role="genre"]/dbk:keyword,
                root($root)//article-meta/kwd-group[@kwd-group-type="genre"]/kwd
            )
            case "category" return
                (root($root)/tei:TEI/@n, "ZZZ")[1]
            case "feature" return (
                idx:get-classification($header, 'feature'),
                $root/dbk:info/dbk:keywordset[@role="feature"]/dbk:keyword
            )
            case "form" return (
                idx:get-classification($header, 'form'),
                $root/dbk:info/dbk:keywordset[@role="form"]/dbk:keyword
            )
            case "period" return (
                idx:get-classification($header, 'period'),
                $root/dbk:info/dbk:keywordset[@role="period"]/dbk:keyword
            )
            case "content" return (
                root($root)//body,
                $root/dbk:section
            )
            case "place" return 
                for $id in ($root//tei:placeName, $root//tei:name[@type="place"], $root//tei:rs[@type='place']) 
                return 
                    (if ($id/@ref) then $id/@ref/string() else (), if ($id/@key) then $id/@key/string() else $id)
            case "person" return 
                for $id in ($root//tei:persName, $root//tei:name[@type="person"], $root//tei:rs[@type='person']) 
                return 
                    (if ($id/@ref) then $id/@ref/string() else (), if ($id/@key) then $id/@key/string() else $id)
            default return
                ()
};

declare function idx:get-genre($header as element()?) {
    for $target in $header//tei:textClass/tei:catRef[@scheme="#genre"]/@target
    let $category := id(substring($target, 2), doc($idx:app-root || "/data/taxonomy.xml"))
    return
        $category/ancestor-or-self::tei:category[parent::tei:category]/tei:catDesc
};

declare function idx:get-classification($header as element()?, $scheme as xs:string) {
    for $target in $header//tei:textClass/tei:catRef[@scheme="#" || $scheme]/@target
    let $category := id(substring($target, 2), doc($idx:app-root || "/data/taxonomy.xml"))
    return
        $category/ancestor-or-self::tei:category[parent::tei:category]/tei:catDesc
};
(:~
 : <div xml:lang="en">
 :   <p>Initial letter of a register entry, for the facet and field <code>initial</code>
 :   (letters of <code>pb-split-list</code>). The name is the first of the names with
 :   <code>@type='sort'</code>, then <code>@type='header'</code> (the name shown), then
 :   <code>@type='main'</code>, then the first name.</p>
 :   <p>balbin-miscellanea: added to the profile file; it must stay here, as
 :   <code>pre-install.xql</code> stores only this module before the data are indexed.</p>
 : </div>
 : <div xml:lang="cs">
 :   <p>Počáteční písmeno záznamu rejstříku pro fasetu a pole <code>initial</code>
 :   (písmena <code>pb-split-list</code>). Jménem je první ze jmen s
 :   <code>@type='sort'</code>, pak <code>@type='header'</code> (zobrazované jméno), pak
 :   <code>@type='main'</code>, pak první jméno.</p>
 :   <p>balbin-miscellanea: doplněno do souboru profilu; musí zůstat zde, protože
 :   <code>pre-install.xql</code> ukládá před indexací dat jen tento modul.</p>
 : </div>
 : @param $names <span xml:lang="en">the name elements of the entry (persName, placeName, orgName)</span> <span xml:lang="cs">prvky se jmény záznamu (persName, placeName, orgName)</span>
 : @param $lang <span xml:lang="en">language of the collation (alphabet), e.g. cs</span> <span xml:lang="cs">jazyk kolace (abecedy), např. cs</span>
 : @return <span xml:lang="en">the letter, see idx:initial</span> <span xml:lang="cs">písmeno, viz idx:initial</span>
 :)
declare function idx:register-initial($names as element()*, $lang as xs:string) as xs:string? {
    let $name := head(($names[@type = 'sort'], $names[@type = 'header'], $names[@type = 'main'], $names))
    return
        idx:initial(string($name), $lang)
};

(:~
 : <div xml:lang="en">
 :   <p>Initial letter of a text by the alphabet of a language, derived from the Unicode
 :   collation of that language (ICU), not from a list of letters:</p>
 :   <ul>
 :     <li>a contraction of the collation is one letter: Czech <i>Chrudim</i> → Ch,
 :     Hungarian <i>dzsungel</i> → Dzs (the shortest prefix of at most three characters
 :     the text starts with at the primary level);</li>
 :     <li>a letter with a diacritic is its own letter where the alphabet has it (Czech Č,
 :     Ř, Š; Polish Ó), otherwise it is filed under the base letter (Czech Á → A);</li>
 :     <li>leading characters other than letters and digits are skipped; a digit gives
 :     <code>0-9</code>.</li>
 :   </ul>
 :   <p>The letter is in title case (Ch, not CH).</p>
 : </div>
 : <div xml:lang="cs">
 :   <p>Počáteční písmeno textu podle abecedy jazyka, odvozené z unicodové kolace tohoto
 :   jazyka (ICU), ne ze seznamu písmen:</p>
 :   <ul>
 :     <li>kontrakce kolace je jedno písmeno: česky <i>Chrudim</i> → Ch, maďarsky
 :     <i>dzsungel</i> → Dzs (nejkratší předpona nejvýš tří znaků, kterou text začíná
 :     na primární úrovni);</li>
 :     <li>písmeno s diakritikou je samostatným písmenem, má-li je abeceda (česky Č, Ř, Š;
 :     polsky Ó), jinak patří pod základní písmeno (česky Á → A);</li>
 :     <li>úvodní znaky kromě písmen a číslic se přeskakují; číslice dává
 :     <code>0-9</code>.</li>
 :   </ul>
 :   <p>Písmeno má velké jen první písmeno (Ch, ne CH).</p>
 : </div>
 : @param $text <span xml:lang="en">the text (name)</span> <span xml:lang="cs">text (jméno)</span>
 : @param $lang <span xml:lang="en">language of the collation, e.g. cs</span> <span xml:lang="cs">jazyk kolace, např. cs</span>
 : @return <span xml:lang="en">the letter; empty for a text without letters and digits</span> <span xml:lang="cs">písmeno; prázdné pro text bez písmen a číslic</span>
 :)
declare function idx:initial($text as xs:string?, $lang as xs:string) as xs:string? {
    let $text := replace(normalize-unicode(normalize-space($text)), '^[^\p{L}\p{N}]+', '')
    let $collation := 'http://www.w3.org/2013/collation/UCA?lang=' || $lang || ';strength=primary'
    return
        if ($text = '') then
            ()
        else if (matches($text, '^\p{N}')) then
            '0-9'
        else
            let $prefix := head((
                for $length in 1 to min((3, string-length($text)))
                let $prefix := substring($text, 1, $length)
                where starts-with($text, $prefix, $collation)
                return $prefix,
                substring($text, 1, 1)
            ))
            let $base := replace(normalize-unicode($prefix, 'NFD'), '\p{Mn}', '')
            let $letter := if (compare($base, $prefix, $collation) = 0) then $base else $prefix
            return
                upper-case(substring($letter, 1, 1)) || lower-case(substring($letter, 2))
};
