<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="3.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:nbsp="https://www.daliboris.cz/ns/xslt/nbsp"
  xmlns:xd="http://www.oxygenxml.com/ns/doc/xsl"
  exclude-result-prefixes="#all">

  <xd:doc scope="stylesheet" xml:lang="en">
    <xd:desc>
      <xd:p>Rules of Czech typography for no-break spaces, independent of the document format: the function
        <xd:i>nbsp:replace</xd:i> replaces an ordinary space (U+0020) with a no-break space (U+00A0) where a line must
        not break. Imported by a stylesheet that knows the format (which text belongs together, which language it
        is in), e.g. <xd:i>tei-nonbreaking-spaces.xsl</xd:i>.</xd:p>
      <xd:p>Extracted from <xd:i>idml-nonbreaking-spaces.xsl</xd:i> of the print repository
        (<xd:i>balbin-miscellanea-print</xd:i>), which knows only the one-letter words, and extended. A no-break space
        comes:</xd:p>
      <xd:ul>
        <xd:li>after a one-letter word (<xd:i>$letters</xd:i>: a i k o s u v z): <xd:i>a v Praze</xd:i>;</xd:li>
        <xd:li>after an abbreviation of <xd:i>$abbreviations</xd:i> with its full stop: <xd:i>sv. Václav</xd:i>,
          <xd:i>s. 25</xd:i>, <xd:i>č. 3</xd:i>;</xd:li>
        <xd:li>between a name and its regnal number (Roman numeral of I, V, X): <xd:i>Karel IV.</xd:i>; the numeral is
          then not joined to the next word;</xd:li>
        <xd:li>after an initial or a one-letter abbreviation (capital letter and full stop) before a capital letter or
          a digit: <xd:i>J. Novák</xd:i>, <xd:i>T. 3</xd:i>;</xd:li>
        <xd:li>after an ordinal number (Arabic or Roman digits and a full stop) before a lower-case letter:
          <xd:i>1. kniha</xd:i>, <xd:i>18. století</xd:i>, <xd:i>II. díl</xd:i>; before a capital letter it most
          likely ends a sentence and is left alone;</xd:li>
        <xd:li>between a number and a unit of <xd:i>$units</xd:i>: <xd:i>5 %</xd:i>, <xd:i>10 zl.</xd:i></xd:li>
      </xd:ul>
      <xd:p>The replacement never changes the length of the text, so a caller may join several text nodes, replace in
        the joined string and cut it back into pieces at the same offsets.</xd:p>
    </xd:desc>
  </xd:doc>
  <xd:doc scope="stylesheet" xml:lang="cs">
    <xd:desc>
      <xd:p>Pravidla české typografie pro pevné mezery nezávislá na formátu dokumentu: funkce
        <xd:i>nbsp:replace</xd:i> nahradí obyčejnou mezeru (U+0020) pevnou (U+00A0) tam, kde se řádek nesmí zlomit.
        Importuje ji šablona, která formát zná (který text patří k sobě, v jakém je jazyce), např.
        <xd:i>tei-nonbreaking-spaces.xsl</xd:i>.</xd:p>
      <xd:p>Vyčleněno z <xd:i>idml-nonbreaking-spaces.xsl</xd:i> tiskového repozitáře
        (<xd:i>balbin-miscellanea-print</xd:i>), který zná jen jednopísmenná slova, a rozšířeno. Pevná mezera
        přijde:</xd:p>
      <xd:ul>
        <xd:li>za jednopísmenné slovo (<xd:i>$letters</xd:i>: a i k o s u v z): <xd:i>a v Praze</xd:i>;</xd:li>
        <xd:li>za zkratku z <xd:i>$abbreviations</xd:i> s její tečkou: <xd:i>sv. Václav</xd:i>, <xd:i>s. 25</xd:i>,
          <xd:i>č. 3</xd:i>;</xd:li>
        <xd:li>mezi jméno a jeho panovnickou číslovku (římské číslice z I, V, X): <xd:i>Karel IV.</xd:i>; číslovka se
          pak nespojí s dalším slovem;</xd:li>
        <xd:li>za iniciálu nebo jednopísmennou zkratku (velké písmeno a tečka) před velkým písmenem nebo číslicí:
          <xd:i>J. Novák</xd:i>, <xd:i>T. 3</xd:i>;</xd:li>
        <xd:li>za řadovou číslovku (arabské nebo římské číslice a tečka) před malým písmenem: <xd:i>1. kniha</xd:i>,
          <xd:i>18. století</xd:i>, <xd:i>II. díl</xd:i>; před velkým písmenem nejspíš končí větu a zůstane
          beze změny;</xd:li>
        <xd:li>mezi číslo a jednotku z <xd:i>$units</xd:i>: <xd:i>5 %</xd:i>, <xd:i>10 zl.</xd:i></xd:li>
      </xd:ul>
      <xd:p>Náhrada nikdy nemění délku textu, takže volající může spojit několik textových uzlů, nahradit ve
        spojeném řetězci a rozřezat ho zpět na kusy na stejných pozicích.</xd:p>
    </xd:desc>
  </xd:doc>

  <xd:doc xml:lang="en"><xd:desc><xd:p>The one-letter words, as the content of a regular expression character class
    (e.g. <xd:i>aikosuvzAIKOSUVZ</xd:i>).</xd:p></xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Jednopísmenná slova jako obsah třídy znaků regulárního výrazu (např.
    <xd:i>aikosuvzAIKOSUVZ</xd:i>).</xd:p></xd:desc></xd:doc>
  <xsl:param name="letters" as="xs:string" select="'aikosuvzAIKOSUVZ'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>Abbreviations followed by a no-break space after their full stop (without the
    full stop, case-sensitive).</xd:p></xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Zkratky, za jejichž tečkou následuje pevná mezera (bez tečky, rozlišují se
    velká a malá písmena).</xd:p></xd:desc></xd:doc>
  <xsl:param name="abbreviations" as="xs:string*"
    select="'č', 'f', 'fol', 'kap', 'r', 's', 'str', 'sv', 'Sv', 'tab', 'Tab', 'tzv'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>Units joined to the preceding number by a no-break space.</xd:p></xd:desc>
  </xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Jednotky připojené k předchozímu číslu pevnou mezerou.</xd:p></xd:desc>
  </xd:doc>
  <xsl:param name="units" as="xs:string*" select="'%', '‰', '°', 'zl', 'kr', 'kg', 'km', 'm', 'cm', 'mm'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>Start of the string or a character that is not a letter, combining mark or
    digit: the left boundary of a word.</xd:p></xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Začátek řetězce nebo znak, který není písmeno, kombinující znaménko ani
    číslice: levá hranice slova.</xd:p></xd:desc></xd:doc>
  <xsl:variable name="nbsp:boundary" as="xs:string" select="'(^|[^\p{L}\p{M}\p{N}])'" />

  <xd:doc xml:lang="en"><xd:desc><xd:p>The rules as pairs of a regular expression and its replacement. A pattern may
    consume only the space it replaces and the characters around it that it puts back; XPath has no lookaround, so
    the character after the space is captured as well.</xd:p></xd:desc></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Pravidla jako dvojice regulárního výrazu a náhrady. Vzor smí spotřebovat
    jen mezeru, kterou nahrazuje, a znaky kolem ní, které vrací zpět; XPath nezná lookaround, proto se zachytí
    i znak za mezerou.</xd:p></xd:desc></xd:doc>
  <xsl:variable name="nbsp:rules" as="array(xs:string)*">
    <!-- one-letter word -->
    <xsl:sequence select="[$nbsp:boundary || '([' || $letters || ']) ', '$1$2&#xA0;']" />
    <!-- abbreviation from the list -->
    <xsl:if test="exists($abbreviations)">
      <xsl:sequence select="[$nbsp:boundary || '(' || string-join($abbreviations ! nbsp:escape(.), '|') || ')\. ',
        '$1$2.&#xA0;']" />
    </xsl:if>
    <!-- regnal number: name and Roman numeral of I, V, X (Karel IV., Ferdinand I.); before the rules of initials
         and ordinals, whose boundary then excludes the no-break space, so that the numeral is not joined to the
         next word as well -->
    <xsl:sequence select="['(\p{Lu}[\p{Ll}\p{M}]+) ([IVX]+\.)([^\p{L}\p{M}\p{N}]|$)', '$1&#xA0;$2$3']" />
    <!-- initial or one-letter abbreviation before a capital letter or a digit; after a no-break space only when it
         follows another initial (J. K. Novák) -->
    <xsl:sequence select="['(^|[^\p{L}\p{M}\p{N}&#xA0;]|\p{Lu}\.&#xA0;)(\p{Lu}\.) ([\p{Lu}\p{N}])', '$1$2&#xA0;$3']" />
    <!-- ordinal number before a lower-case letter -->
    <xsl:sequence select="['(^|[^\p{L}\p{M}\p{N}&#xA0;])(\p{N}+\.|[IVXLCDM]+\.) (\p{Ll})', '$1$2&#xA0;$3']" />
    <!-- number and unit; the unit must end there (not "5 kusů" for "k") -->
    <xsl:if test="exists($units)">
      <xsl:sequence select="['(\p{N}) (' || string-join($units ! nbsp:escape(.), '|') || ')([^\p{L}\p{M}\p{N}]|$)',
        '$1&#xA0;$2$3']" />
    </xsl:if>
  </xsl:variable>

  <xd:doc xml:lang="en"><xd:desc><xd:p>Replaces the spaces after which a line must not break with no-break spaces.
    Each rule runs twice: a match consumes the character that a following match needs as its left boundary
    (<xd:i>a v Praze</xd:i>, <xd:i>J. K. Novák</xd:i>).</xd:p></xd:desc>
    <xd:param name="text">The text.</xd:param>
    <xd:return>The text with no-break spaces, of the same length.</xd:return></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Nahradí mezery, za nimiž se řádek nesmí zlomit, pevnými mezerami. Každé
    pravidlo proběhne dvakrát: shoda spotřebuje znak, který následující shoda potřebuje jako levou hranici
    (<xd:i>a v Praze</xd:i>, <xd:i>J. K. Novák</xd:i>).</xd:p></xd:desc>
    <xd:param name="text">Text.</xd:param>
    <xd:return>Text s pevnými mezerami, stejně dlouhý.</xd:return></xd:doc>
  <xsl:function name="nbsp:replace" as="xs:string">
    <xsl:param name="text" as="xs:string" />
    <xsl:sequence select="fold-left($nbsp:rules, $text, function($t, $rule) {
      $t => replace($rule(1), $rule(2)) => replace($rule(1), $rule(2)) })" />
  </xsl:function>

  <xd:doc xml:lang="en"><xd:desc><xd:p>Escapes the characters with a special meaning in a regular expression.</xd:p>
  </xd:desc>
    <xd:param name="literal">A literal string.</xd:param>
    <xd:return>The string usable inside a regular expression.</xd:return></xd:doc>
  <xd:doc xml:lang="cs"><xd:desc><xd:p>Uvodí znaky se zvláštním významem v regulárním výrazu.</xd:p></xd:desc>
    <xd:param name="literal">Doslovný řetězec.</xd:param>
    <xd:return>Řetězec použitelný v regulárním výrazu.</xd:return></xd:doc>
  <xsl:function name="nbsp:escape" as="xs:string">
    <xsl:param name="literal" as="xs:string" />
    <xsl:sequence select="replace($literal, '([.\\?*+{}()\[\]|^$-])', '\\$1')" />
  </xsl:function>

</xsl:stylesheet>
