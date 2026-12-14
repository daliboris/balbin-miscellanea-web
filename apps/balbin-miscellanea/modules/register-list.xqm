xquery version "3.1";

(:~
 : <div xml:lang="en">
 :   <p>Lists of register entries for <code>pb-split-list</code>, independent of the kind of
 :   register. The letters come from the data: the facet <code>initial</code> of the
 :   entries (<code>collection.xconf</code> of the data package <code>balbin-miscellanea-data</code>, function <code>idx:register-initial</code> in
 :   <code>index.xql</code>), so they follow the alphabet of the language of the collation,
 :   with Ch or Ř in Czech, and only letters with entries are offered. The category
 :   <code>all</code> is last, labelled by <code>pb-i18n</code> in the language of the
 :   interface.</p>
 :   <p>The entries of a letter are transformed by the ODD in one call: a call of
 :   <code>$pm-config:web-transform</code> costs 30–100 ms regardless of its input, so
 :   one call per entry took 73 s for the 1,827 persons.</p>
 : </div>
 : <div xml:lang="cs">
 :   <p>Seznamy záznamů rejstříků pro <code>pb-split-list</code>, nezávislé na druhu
 :   rejstříku. Písmena pocházejí z dat: z fasety <code>initial</code> záznamů
 :   (<code>collection.xconf</code> datového balíčku <code>balbin-miscellanea-data</code>, funkce <code>idx:register-initial</code> v
 :   <code>index.xql</code>), takže odpovídají abecedě jazyka kolace, česky i s Ch nebo Ř,
 :   a nabízejí se jen písmena, která mají záznamy. Kategorie <code>all</code> je poslední,
 :   s popiskem <code>pb-i18n</code> v jazyce rozhraní.</p>
 :   <p>Záznamy písmene se převádějí pomocí ODD jedním voláním: volání
 :   <code>$pm-config:web-transform</code> stojí 30–100 ms bez ohledu na vstup, takže
 :   volání po jednotlivých záznamech trvalo pro 1827 osob 73 s.</p>
 : </div>
 :)
module namespace rl="https://balbin-miscellanea.example.org/ns/register-list";

import module namespace config="http://www.tei-c.org/tei-simple/config" at "config.xqm";
import module namespace pm-config="http://www.tei-c.org/tei-simple/pm-config" at "pm-config.xql";

(:~
 : <div xml:lang="en"><p>Value of the category for all entries (pb-split-list and the
 : registers profile use it).</p></div>
 : <div xml:lang="cs"><p>Hodnota kategorie pro všechny záznamy (používá ji pb-split-list
 : a profil registers).</p></div>
 :)
declare variable $rl:ALL := 'all';

(:~
 : <div xml:lang="en"><p>List of entries for pb-split-list. With at most
 : <code>limit</code> entries (or <code>limit</code> negative) all of them are returned
 : without categories. Otherwise the entries of the requested letter, of the first letter
 : when no category is given or the requested letter has no entries, or all entries for
 : the category <code>all</code> (entries without a name are listed only there); the
 : categories are the letters of the facet <code>initial</code> of all found entries with
 : their counts, ordered by the collation, and <code>all</code>.</p></div>
 : <div xml:lang="cs"><p>Seznam záznamů pro pb-split-list. Při nejvýš <code>limit</code>
 : záznamech (nebo záporném <code>limit</code>) se vracejí všechny bez kategorií. Jinak
 : záznamy požadovaného písmene, prvního písmene, není-li kategorie zadána nebo nemá-li
 : požadované písmeno záznamy, nebo všechny záznamy pro kategorii <code>all</code> (záznamy
 : beze jména jsou jen tam); kategoriemi jsou písmena fasety
 : <code>initial</code> všech nalezených záznamů s počty, seřazená podle kolace,
 : a <code>all</code>.</p></div>
 : @param $request <span xml:lang="en">roaster request; parameters category, limit, search, odd, description (on: with notes)</span> <span xml:lang="cs">požadavek roasteru; parametry category, limit, search, odd, description (on: s poznámkami)</span>
 : @param $select <span xml:lang="en">function returning the entries for an optional search string; they must be results of ft:query (the facets come from them), e.g. <code>//tei:person[ft:query(., ())]</code> for all</span> <span xml:lang="cs">funkce, která vrací záznamy pro nepovinný hledaný řetězec; musí to být výsledky ft:query (z nich pocházejí fasety), např. <code>//tei:person[ft:query(., ())]</code> pro všechny</span>
 : @param $label <span xml:lang="en">function returning the name of an entry used for sorting</span> <span xml:lang="cs">funkce, která vrací jméno záznamu pro řazení</span>
 : @param $options <span xml:lang="en">map: lang (language of the collation, the same as in collection.xconf of the data package; default $config:default-language), all-label (i18n key of the label of all; default balbin.split-list-all)</span> <span xml:lang="cs">mapa: lang (jazyk kolace, stejný jako v collection.xconf datového balíčku; výchozí $config:default-language), all-label (klíč i18n popisku všech; výchozí balbin.split-list-all)</span>
 : @return <span xml:lang="en">map with items (HTML of the entries) and categories (category, count, label)</span> <span xml:lang="cs">mapa s items (HTML záznamů) a categories (category, count, label)</span>
 :)
declare function rl:list($request as map(*), $select as function(*), $label as function(*),
        $options as map(*)) as map(*) {
    let $lang := head(($options?lang, $config:default-language))
    let $collation := 'http://www.w3.org/2013/collation/UCA?lang=' || $lang
    let $search := normalize-space($request?parameters?search)[.]
    let $requested := normalize-space($request?parameters?category)[.]
    let $limit := head(($request?parameters?limit, -1))
    let $odd := head(($request?parameters?odd, $config:default-odd))
    let $params := map {
        "mode": "register-overview",
        "show-notes": $request?parameters?description = 'on'
    }
    let $entries := $select($search)
    let $total := count($entries)
    return
        if ($limit < 0 or $total <= $limit) then
            map {
                "items": rl:transform(rl:sort($entries, $label, $collation), $params, $odd),
                "categories": []
            }
        else
            let $facets := ft:facets($entries, 'initial', ())
            let $letters := sort(map:keys($facets), $collation)
            (: a letter without entries (e.g. after a new search) falls back to the first one :)
            let $letter := if ($requested = ($letters, $rl:ALL)) then $requested else head($letters)
            let $selected :=
                if ($letter = $rl:ALL) then $entries
                else $entries[ft:field(., 'initial') = $letter]
            return
                map {
                    "items": rl:transform(rl:sort($selected, $label, $collation), $params, $odd),
                    "categories": array {
                        for $l in $letters
                        return map { "category": $l, "count": $facets($l) },
                        map {
                            "category": $rl:ALL,
                            "count": $total,
                            "label": '<pb-i18n key="' || head(($options?all-label, 'balbin.split-list-all'))
                                || '">' || $rl:ALL || '</pb-i18n>'
                        }
                    }
                }
};

(:~
 : <div xml:lang="en"><p>The entries before and after an entry in the order of the list
 : of all entries (category <code>all</code> without a search): sorted by the names with the
 : collation of the language, as <code>rl:list</code> sorts them.</p></div>
 : <div xml:lang="cs"><p>Záznamy před záznamem a za ním v pořadí seznamu všech záznamů
 : (kategorie <code>all</code> bez hledání): seřazené podle jmen kolací jazyka, jak je řadí
 : <code>rl:list</code>.</p></div>
 : @param $entries <span xml:lang="en">all entries of the register</span> <span xml:lang="cs">všechny záznamy rejstříku</span>
 : @param $entry <span xml:lang="en">the entry</span> <span xml:lang="cs">záznam</span>
 : @param $label <span xml:lang="en">function returning the name of an entry used for sorting (the same as for rl:list)</span> <span xml:lang="cs">funkce, která vrací jméno záznamu pro řazení (stejná jako pro rl:list)</span>
 : @param $lang <span xml:lang="en">language of the collation</span> <span xml:lang="cs">jazyk kolace</span>
 : @return <span xml:lang="en">map with previous and next (the entries, empty at the start or the end of the list)</span> <span xml:lang="cs">mapa s previous a next (záznamy, na začátku nebo konci seznamu prázdné)</span>
 :)
declare function rl:neighbours($entries as element()*, $entry as element(), $label as function(*),
        $lang as xs:string) as map(*) {
    let $sorted := rl:sort($entries, $label, 'http://www.w3.org/2013/collation/UCA?lang=' || $lang)
    let $pos := head(for $e at $i in $sorted where $e is $entry return $i)
    return
        map {
            "previous": if ($pos > 1) then $sorted[$pos - 1] else (),
            "next": if (exists($pos)) then $sorted[$pos + 1] else ()
        }
};

(:~
 : <div xml:lang="en"><p>Entries sorted by their names with the collation.</p></div>
 : <div xml:lang="cs"><p>Záznamy seřazené podle jmen kolací.</p></div>
 : @param $entries <span xml:lang="en">the entries</span> <span xml:lang="cs">záznamy</span>
 : @param $label <span xml:lang="en">function returning the name of an entry</span> <span xml:lang="cs">funkce, která vrací jméno záznamu</span>
 : @param $collation <span xml:lang="en">URI of the collation</span> <span xml:lang="cs">URI kolace</span>
 : @return <span xml:lang="en">the sorted entries</span> <span xml:lang="cs">seřazené záznamy</span>
 :)
declare %private function rl:sort($entries as element()*, $label as function(*),
        $collation as xs:string) as element()* {
    sort($entries, $collation, function($entry) { normalize-space($label($entry)) })
};

(:~
 : <div xml:lang="en"><p>HTML of the entries, each in <code>div.split-list-item</code>.
 : All entries are transformed in one call; if that does not give one node per entry
 : (a model returning several nodes or none, a style element of renditions), they are
 : transformed one by one.</p></div>
 : <div xml:lang="cs"><p>HTML záznamů, každý v <code>div.split-list-item</code>. Všechny
 : záznamy se převádějí jedním voláním; nedá-li to jeden uzel na záznam (model vracející
 : víc uzlů nebo žádný, prvek style s renditions), převádějí se po jednom.</p></div>
 : @param $entries <span xml:lang="en">the entries in the order of the list</span> <span xml:lang="cs">záznamy v pořadí seznamu</span>
 : @param $params <span xml:lang="en">parameters of the transformation</span> <span xml:lang="cs">parametry převodu</span>
 : @param $odd <span xml:lang="en">name of the ODD</span> <span xml:lang="cs">název ODD</span>
 : @return <span xml:lang="en">array of the HTML of the entries</span> <span xml:lang="cs">pole HTML záznamů</span>
 :)
declare %private function rl:transform($entries as element()*, $params as map(*),
        $odd as xs:string) as array(*) {
    let $html := if (exists($entries)) then $pm-config:web-transform($entries, $params, $odd) else ()
    return
        array {
            if (count($html) = count($entries)) then
                $html ! <div class="split-list-item">{ . }</div>
            else
                for $entry in $entries
                return <div class="split-list-item">{ $pm-config:web-transform($entry, $params, $odd) }</div>
        }
};
