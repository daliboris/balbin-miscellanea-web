<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xd="http://www.oxygenxml.com/ns/doc/xsl"
    exclude-result-prefixes="xd"
    version="3.0">

    <xd:doc scope="stylesheet" xml:lang="en">
        <xd:desc>
            <xd:p>Removes the indentation between elements: whitespace-only text nodes containing a line break,
                outside xml:space="preserve". The data of the edition are serialized with indentation and carry the
                meaningful spaces explicitly (seg, placeName … with xml:space="preserve"); in mixed content the
                indentation would show as a space before punctuation (docs/gotchas.md).</xd:p>
            <xd:p>Taken over from scripts/prepare-data.xsl (step bmw:remove-indentation of
                src/xproc/prepare-data-xpc-lib.xpl).</xd:p>
        </xd:desc>
    </xd:doc>
    <xd:doc scope="stylesheet" xml:lang="cs">
        <xd:desc>
            <xd:p>Odstraní odsazení mezi prvky: textové uzly jen z bílých znaků se zalomením řádku mimo
                xml:space="preserve". Data edice jsou serializována s odsazením a významné mezery nesou výslovně
                (seg, placeName … s xml:space="preserve"); ve smíšeném obsahu by se odsazení zobrazilo jako mezera
                před interpunkcí (docs/gotchas.md).</xd:p>
            <xd:p>Převzato ze scripts/prepare-data.xsl (krok bmw:remove-indentation knihovny
                src/xproc/prepare-data-xpc-lib.xpl).</xd:p>
        </xd:desc>
    </xd:doc>

    <xsl:mode on-no-match="shallow-copy"/>

    <xd:doc xml:lang="en">
        <xd:desc><xd:p>Indentation between elements (outside xml:space="preserve") is dropped.</xd:p></xd:desc>
    </xd:doc>
    <xd:doc xml:lang="cs">
        <xd:desc><xd:p>Odsazení mezi prvky (mimo xml:space="preserve") se vypustí.</xd:p></xd:desc>
    </xd:doc>
    <xsl:template match="text()[not(normalize-space())][contains(., '&#10;')]
        [not(ancestor::*[@xml:space][1]/@xml:space = 'preserve')]"/>

</xsl:stylesheet>
