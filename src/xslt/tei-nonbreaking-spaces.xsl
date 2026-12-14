<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:map="http://www.w3.org/2005/xpath-functions/map"
  xmlns:tei="http://www.tei-c.org/ns/1.0"
  xmlns:nbsp="https://www.daliboris.cz/ns/xslt/nbsp"
  xmlns:xd="http://www.oxygenxml.com/ns/doc/xsl"
  xpath-default-namespace="http://www.tei-c.org/ns/1.0"
  exclude-result-prefixes="#all">

  <xsl:import href="nonbreaking-spaces-rules.xsl" />

  <xd:doc scope="stylesheet" xml:lang="en">
    <xd:desc>
      <xd:p>Puts no-break spaces (U+00A0) into the text of a TEI document by the rules of
        <xd:i>nonbreaking-spaces-rules.xsl</xd:i> (one-letter words, abbreviations, initials, ordinal numbers, units).
        Only <xd:i>/TEI/text</xd:i> is changed, and only text in one of <xd:i>$languages</xd:i>; the header, the
        <xd:i>standOff</xd:i> and attributes stay as they are.</xd:p>
      <xd:p>The language of a text node is the nearest <xd:i>@xml:lang</xd:i> of its ancestors, otherwise
        <xd:i>$default-language</xd:i>.</xd:p>
      <xd:p>Words are recognised across elements: the text of a block (<xd:i>$blocks</xd:i>: p, head, note …) is joined
        from all its text nodes, replaced as one string and cut back at the same offsets. So <xd:i>v </xd:i> at the
        end of a <xd:i>seg</xd:i> before a <xd:i>placeName</xd:i>, or <xd:i>1. </xd:i> before an <xd:i>hi</xd:i>
        starting with a lower-case word, get their no-break space. Inline elements (seg, hi, persName, pb …) do not
        break a word; a nested block (a note inside a paragraph) or an element of <xd:i>$breaks</xd:i> counts as a
        non-letter, and its own text is processed on its own.</xd:p>
      <xd:p>Adapted from <xd:i>idml-nonbreaking-spaces.xsl</xd:i> of <xd:i>balbin-miscellanea-print</xd:i>, which
        carries only the two preceding characters into the next text node and so cannot look ahead.</xd:p>
    </xd:desc>
  </xd:doc>
  <xd:doc scope="stylesheet" xml:lang="cs">
    <xd:desc>
      <xd:p>Vloží do textu dokumentu TEI pevné mezery (U+00A0) podle pravidel z
        <xd:i>nonbreaking-spaces-rules.xsl</xd:i> (jednopísmenná slova, zkratky, iniciály, řadové číslovky, jednotky).
        Mění se jen <xd:i>/TEI/text</xd:i> a jen text v některém z jazyků <xd:i>$languages</xd:i>; hlavička,
        <xd:i>standOff</xd:i> a atributy zůstanou beze změny.</xd:p>
      <xd:p>Jazyk textového uzlu je nejbližší <xd:i>@xml:lang</xd:i> jeho předků, jinak
        <xd:i>$default-language</xd:i>.</xd:p>
      <xd:p>Slova se rozpoznávají přes hranice prvků: text bloku (<xd:i>$blocks</xd:i>: p, head, note …) se spojí ze
        všech jeho textových uzlů, nahradí se jako jeden řetězec a rozřeže zpět na stejných pozicích. Pevnou mezeru
        tak dostane i <xd:i>v </xd:i> na konci <xd:i>seg</xd:i> před <xd:i>placeName</xd:i> nebo <xd:i>1. </xd:i>
        před <xd:i>hi</xd:i>, které začíná slovem s malým písmenem. Vnořené prvky (seg, hi, persName, pb …) slovo
        nepřerušují; vnořený blok (poznámka v odstavci) nebo prvek z <xd:i>$breaks</xd:i> se počítá jako nepísmeno
        a jeho text se zpracuje samostatně.</xd:p>
      <xd:p>Upraveno podle <xd:i>idml-nonbreaking-spaces.xsl</xd:i> z <xd:i>balbin-miscellanea-print</xd:i>, který
        do dalšího textového uzlu přenáší jen dva předchozí znaky, a nevidí proto dopředu.</xd:p>
    </xd:desc>
  </xd:doc>

  <xsl:mode on-no-match="shallow-copy" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>Languages (values of <xd:i>xml:lang</xd:i>) whose text is changed.</xd:p>
  </xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Jazyky (hodnoty <xd:i>xml:lang</xd:i>), jejichž text se mění.</xd:p>
  </xd:desc></xd:doc>
  <xsl:param name="languages" as="xs:string*" select="'cs'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>Language of a text without <xd:i>xml:lang</xd:i> on any ancestor.</xd:p>
  </xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Jazyk textu, u jehož předků není <xd:i>xml:lang</xd:i>.</xd:p></xd:desc>
  </xd:doc>
  <xsl:param name="default-language" as="xs:string" select="'cs'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>Local names of the TEI elements whose text runs on (blocks).</xd:p>
  </xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Místní jména prvků TEI se souvislým textem (bloky).</xd:p></xd:desc>
  </xd:doc>
  <xsl:param name="blocks" as="xs:string*" select="'ab', 'byline', 'cell', 'closer', 'dateline', 'figDesc',
    'head', 'item', 'l', 'note', 'opener', 'p', 'salute', 'signed', 'trailer'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>Local names of further TEI elements that break a word without being a block
    (their text outside a block is left alone).</xd:p></xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Místní jména dalších prvků TEI, které přerušují slovo, aniž by byly blokem
    (jejich text mimo blok zůstane beze změny).</xd:p></xd:desc></xd:doc>
  <xsl:param name="breaks" as="xs:string*" select="'figure', 'floatingText', 'formula', 'graphic', 'lg', 'list',
    'table'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>The document: computes the changes of its text once and hands them to the
    templates of its descendants.</xd:p></xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Dokument: jednou spočítá změny jeho textu a předá je šablonám jeho
    potomků.</xd:p></xd:desc></xd:doc>
  <xsl:template match="TEI">
    <xsl:next-match>
      <xsl:with-param name="changes" as="map(xs:string, xs:string)" select="nbsp:changes(.)" tunnel="yes" />
    </xsl:next-match>
  </xsl:template>

  <xd:doc xml:lang="en"><xd:desc><xd:p>Text of the body: the changed value, if any.</xd:p></xd:desc>
    <xd:param name="changes">The changes of the document (<xd:i>nbsp:changes</xd:i>).</xd:param></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Text těla: změněná hodnota, pokud existuje.</xd:p></xd:desc>
    <xd:param name="changes">Změny dokumentu (<xd:i>nbsp:changes</xd:i>).</xd:param></xd:doc>
  <xsl:template match="TEI/text//text()">
    <xsl:param name="changes" as="map(xs:string, xs:string)" tunnel="yes" />
    <xsl:value-of select="($changes(generate-id(.)), .)[1]" />
  </xsl:template>

  <xd:doc xml:lang="en"><xd:desc><xd:p>New values of the changed text nodes of a document. Within each block of its
    text, the adjacent text nodes (not separated by a nested block or a break) form a run; a run is replaced as one
    string and cut back at the same offsets.</xd:p></xd:desc>
    <xd:param name="tei">The TEI element.</xd:param>
    <xd:return>New values keyed by <xd:i>generate-id()</xd:i> of the text node.</xd:return></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Nové hodnoty změněných textových uzlů dokumentu. V každém bloku jeho textu
    tvoří sousední textové uzly (neoddělené vnořeným blokem ani přerušením) úsek; úsek se nahradí jako jeden řetězec
    a rozřeže zpět na stejných pozicích.</xd:p></xd:desc>
    <xd:param name="tei">Prvek TEI.</xd:param>
    <xd:return>Nové hodnoty podle <xd:i>generate-id()</xd:i> textového uzlu.</xd:return></xd:doc>
  <xsl:function name="nbsp:changes" as="map(xs:string, xs:string)">
    <xsl:param name="tei" as="element(TEI)" />
    <xsl:map>
      <xsl:for-each select="$tei/text//*[nbsp:is-block(.)]">
        <xsl:variable name="block" select="." />
        <!-- this block's own items: its text, and the nested blocks and breaks; text of a nested one is left to it -->
        <xsl:variable name="items" as="node()*"
          select="descendant::node()[self::text() or nbsp:is-block(.) or nbsp:is-break(.)][nbsp:owner(.) is $block]" />
        <xsl:for-each-group select="$items" group-adjacent="self::text() => exists()">
          <xsl:if test="current-grouping-key()">
            <xsl:variable name="run" as="xs:string" select="string-join(current-group())" />
            <xsl:variable name="new" as="xs:string" select="nbsp:replace($run)" />
            <xsl:if test="$new ne $run">
              <xsl:iterate select="current-group()">
                <xsl:param name="offset" as="xs:integer" select="0" />
                <xsl:variable name="length" as="xs:integer" select="string-length(.)" />
                <xsl:variable name="piece" as="xs:string" select="substring($new, $offset + 1, $length)" />
                <xsl:if test="$piece ne string(.) and nbsp:language(.) = $languages">
                  <xsl:map-entry key="generate-id(.)" select="$piece" />
                </xsl:if>
                <xsl:next-iteration>
                  <xsl:with-param name="offset" select="$offset + $length" />
                </xsl:next-iteration>
              </xsl:iterate>
            </xsl:if>
          </xsl:if>
        </xsl:for-each-group>
      </xsl:for-each>
    </xsl:map>
  </xsl:function>

  <xd:doc xml:lang="en"><xd:desc><xd:p>Is the node a block?</xd:p></xd:desc>
    <xd:param name="node">A node.</xd:param>
    <xd:return>True for a TEI element of <xd:i>$blocks</xd:i>.</xd:return></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Je uzel blokem?</xd:p></xd:desc>
    <xd:param name="node">Uzel.</xd:param>
    <xd:return>Pravda pro prvek TEI z <xd:i>$blocks</xd:i>.</xd:return></xd:doc>
  <xsl:function name="nbsp:is-block" as="xs:boolean">
    <xsl:param name="node" as="node()" />
    <xsl:sequence select="$node instance of element() and namespace-uri($node) eq 'http://www.tei-c.org/ns/1.0'
      and local-name($node) = $blocks" />
  </xsl:function>

  <xd:doc xml:lang="en"><xd:desc><xd:p>Does the node break a word without being a block?</xd:p></xd:desc>
    <xd:param name="node">A node.</xd:param>
    <xd:return>True for a TEI element of <xd:i>$breaks</xd:i>.</xd:return></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Přerušuje uzel slovo, aniž by byl blokem?</xd:p></xd:desc>
    <xd:param name="node">Uzel.</xd:param>
    <xd:return>Pravda pro prvek TEI z <xd:i>$breaks</xd:i>.</xd:return></xd:doc>
  <xsl:function name="nbsp:is-break" as="xs:boolean">
    <xsl:param name="node" as="node()" />
    <xsl:sequence select="$node instance of element() and namespace-uri($node) eq 'http://www.tei-c.org/ns/1.0'
      and local-name($node) = $breaks" />
  </xsl:function>

  <xd:doc xml:lang="en"><xd:desc><xd:p>The block or break a node belongs to.</xd:p></xd:desc>
    <xd:param name="node">A node.</xd:param>
    <xd:return>Its nearest ancestor that is a block or a break, or empty.</xd:return></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Blok nebo přerušení, k němuž uzel patří.</xd:p></xd:desc>
    <xd:param name="node">Uzel.</xd:param>
    <xd:return>Jeho nejbližší předek, který je blokem nebo přerušením, nebo prázdná sekvence.</xd:return></xd:doc>
  <xsl:function name="nbsp:owner" as="element()?">
    <xsl:param name="node" as="node()" />
    <xsl:sequence select="$node/ancestor::*[nbsp:is-block(.) or nbsp:is-break(.)][1]" />
  </xsl:function>

  <xd:doc xml:lang="en"><xd:desc><xd:p>Language of a text node.</xd:p></xd:desc>
    <xd:param name="text">The text node.</xd:param>
    <xd:return>The nearest <xd:i>@xml:lang</xd:i> of its ancestors, else <xd:i>$default-language</xd:i>.</xd:return>
  </xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Jazyk textového uzlu.</xd:p></xd:desc>
    <xd:param name="text">Textový uzel.</xd:param>
    <xd:return>Nejbližší <xd:i>@xml:lang</xd:i> jeho předků, jinak <xd:i>$default-language</xd:i>.</xd:return>
  </xd:doc>
  <xsl:function name="nbsp:language" as="xs:string">
    <xsl:param name="text" as="text()" />
    <xsl:sequence select="string(($text/ancestor::*[@xml:lang][1]/@xml:lang, $default-language)[1])" />
  </xsl:function>

</xsl:stylesheet>
