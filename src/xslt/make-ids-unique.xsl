<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:xd="http://www.oxygenxml.com/ns/doc/xsl"
    exclude-result-prefixes="xs xd"
    version="3.0">

    <xd:doc scope="stylesheet" xml:lang="en">
        <xd:desc>
            <xd:p>Makes xml:id values unique: the first occurrence keeps its value, every further one gets the
                suffix "-dup2", "-dup3" … (docs/gotchas.md).</xd:p>
            <xd:p>Taken over from scripts/prepare-data.xsl (step bmw:make-ids-unique of
                src/xproc/prepare-data-xpc-lib.xpl).</xd:p>
        </xd:desc>
    </xd:doc>
    <xd:doc scope="stylesheet" xml:lang="cs">
        <xd:desc>
            <xd:p>Zajistí jedinečné hodnoty xml:id: první výskyt si hodnotu ponechá, každý další dostane příponu
                „-dup2“, „-dup3“ … (docs/gotchas.md).</xd:p>
            <xd:p>Převzato ze scripts/prepare-data.xsl (krok bmw:make-ids-unique knihovny
                src/xproc/prepare-data-xpc-lib.xpl).</xd:p>
        </xd:desc>
    </xd:doc>

    <xsl:mode on-no-match="shallow-copy"/>

    <xd:doc xml:lang="en">
        <xd:desc><xd:p>All xml:id attributes of the document by value.</xd:p></xd:desc>
    </xd:doc>
    <xd:doc xml:lang="cs">
        <xd:desc><xd:p>Všechny atributy xml:id dokumentu podle hodnoty.</xd:p></xd:desc>
    </xd:doc>
    <xsl:key name="ids" match="@xml:id" use="string()"/>

    <xd:doc xml:lang="en">
        <xd:desc><xd:p>A repeated xml:id gets the number of its occurrence as a suffix.</xd:p></xd:desc>
    </xd:doc>
    <xd:doc xml:lang="cs">
        <xd:desc><xd:p>Opakované xml:id dostane jako příponu pořadí svého výskytu.</xd:p></xd:desc>
    </xd:doc>
    <xsl:template match="@xml:id">
        <xsl:variable name="same" select="key('ids', string())" as="attribute()*"/>
        <xsl:variable name="position" select="index-of($same ! generate-id(..), generate-id(..))" as="xs:integer"/>
        <xsl:attribute name="xml:id" select="if ($position gt 1) then . || '-dup' || $position else ."/>
    </xsl:template>

</xsl:stylesheet>
