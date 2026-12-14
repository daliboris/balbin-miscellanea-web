<?xml version="1.0" encoding="UTF-8"?>
<!--
  Preparation of the input data (_data) for the web, in steps; the source data are not changed.
  Entry pipeline: src/run/prepare-data.xpl (called by Copy-Data / copy_data of scripts/lib.*).
  Příprava vstupních dat (_data) pro web po krocích; zdrojová data se nemění.
  Vstupní pipeline: src/run/prepare-data.xpl (volá ji Copy-Data / copy_data ze scripts/lib.*).
-->
<p:library xmlns:p="http://www.w3.org/ns/xproc"
  xmlns:c="http://www.w3.org/ns/xproc-step"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:tei="http://www.tei-c.org/ns/1.0"
  xmlns:bmw="https://www.daliboris.cz/ns/xproc/balbin-miscellanea/web"
  version="3.0">

  <p:documentation>
    <p xml:lang="en">Steps preparing a copy of a data file for the web app: removal of the indentation, unique
      xml:id, marking of a language, no-break spaces in the Czech text.</p>
    <p xml:lang="cs">Kroky, které připraví kopii datového souboru pro webovou aplikaci: odstranění odsazení,
      jedinečné xml:id, označení jazyka, pevné mezery v českém textu.</p>
  </p:documentation>

  <!-- ===================================================================== -->
  <p:declare-step type="bmw:remove-indentation">
    <p:documentation>
      <p xml:lang="en">Removes the indentation between elements outside xml:space="preserve"
        (src/xslt/remove-indentation.xsl).</p>
      <p xml:lang="cs">Odstraní odsazení mezi prvky mimo xml:space="preserve"
        (src/xslt/remove-indentation.xsl).</p>
    </p:documentation>
    <p:input port="source" />
    <p:output port="result" />
    <p:xslt>
      <p:with-input port="stylesheet" href="../xslt/remove-indentation.xsl" />
    </p:xslt>
  </p:declare-step>

  <!-- ===================================================================== -->
  <p:declare-step type="bmw:make-ids-unique">
    <p:documentation>
      <p xml:lang="en">Gives every repeated xml:id the suffix -dup2, -dup3 … (src/xslt/make-ids-unique.xsl).</p>
      <p xml:lang="cs">Dá každému opakovanému xml:id příponu -dup2, -dup3 … (src/xslt/make-ids-unique.xsl).</p>
    </p:documentation>
    <p:input port="source" />
    <p:output port="result" />
    <p:xslt>
      <p:with-input port="stylesheet" href="../xslt/make-ids-unique.xsl" />
    </p:xslt>
  </p:declare-step>

  <!-- ===================================================================== -->
  <p:declare-step type="bmw:mark-language">
    <p:documentation>
      <p xml:lang="en">Sets xml:lang on the elements matching a pattern that have none, e.g. Balbín's Latin
        references (tei:bibl[@resp = '#bb']), so that later steps tell their language. Without a pattern the
        document passes unchanged.</p>
      <p xml:lang="cs">Nastaví xml:lang prvkům odpovídajícím vzoru, které ho nemají, např. Balbínovým latinským
        odkazům (tei:bibl[@resp = '#bb']), aby další kroky poznaly jejich jazyk. Bez vzoru projde dokument beze
        změny.</p>
    </p:documentation>
    <p:input port="source" />
    <p:output port="result" />
    <!-- XSLT match pattern; prefix tei bound / vzor XSLT; prefix tei je svázán -->
    <p:option name="match" as="xs:string?" />
    <p:option name="language" as="xs:string" required="true" />
    <p:choose>
      <p:when test="$match || '' ne ''">
        <p:add-attribute attribute-name="xml:lang" attribute-value="{$language}"
          match="({$match})[not(@xml:lang)]" />
      </p:when>
      <p:otherwise>
        <p:identity />
      </p:otherwise>
    </p:choose>
  </p:declare-step>

  <!-- ===================================================================== -->
  <p:declare-step type="bmw:nonbreaking-spaces">
    <p:documentation>
      <p xml:lang="en">Puts no-break spaces into the text of a TEI document in the given languages: after one-letter
        words, abbreviations, initials and ordinal numbers, before units (src/xslt/tei-nonbreaking-spaces.xsl,
        rules in src/xslt/nonbreaking-spaces-rules.xsl).</p>
      <p xml:lang="cs">Vloží do textu dokumentu TEI v daných jazycích pevné mezery: za jednopísmenná slova, zkratky,
        iniciály a řadové číslovky, před jednotky (src/xslt/tei-nonbreaking-spaces.xsl, pravidla v
        src/xslt/nonbreaking-spaces-rules.xsl).</p>
    </p:documentation>
    <p:input port="source" />
    <p:output port="result" />
    <p:option name="languages" as="xs:string+" required="true" />
    <p:option name="default-language" as="xs:string" required="true" />
    <p:xslt>
      <p:with-input port="stylesheet" href="../xslt/tei-nonbreaking-spaces.xsl" />
      <p:with-option name="parameters"
        select="map { xs:QName('languages') : $languages, xs:QName('default-language') : $default-language }" />
    </p:xslt>
  </p:declare-step>

  <!-- ===================================================================== -->
  <p:declare-step type="bmw:store-debug">
    <p:documentation>
      <p xml:lang="en">Passes the document through; with debug-path it also stores it there as {file-name}.xml.</p>
      <p xml:lang="cs">Propustí dokument; s debug-path ho tam navíc uloží jako {file-name}.xml.</p>
    </p:documentation>
    <p:input port="source" />
    <p:output port="result" />
    <p:option name="debug-path" as="xs:string?" select="()" />
    <p:option name="base-uri" as="xs:anyURI" select="static-base-uri()" />
    <p:option name="file-name" as="xs:string" required="true" />
    <p:choose>
      <p:when test="$debug-path || '' ne ''">
        <p:store href="{p:urify($debug-path, $base-uri)}/{$file-name}.xml"
          serialization="map { 'method' : 'xml', 'encoding' : 'UTF-8', 'indent' : false() }" />
      </p:when>
      <p:otherwise>
        <p:identity />
      </p:otherwise>
    </p:choose>
  </p:declare-step>

  <!-- ===================================================================== -->
  <p:declare-step type="bmw:prepare-document">
    <p:documentation>
      <p xml:lang="en">Prepares one document for the web: removes the indentation, makes xml:id unique and, with
        nonbreaking-spaces, marks the language of latin-match and puts no-break spaces into the text. With
        debug-path each intermediate result is stored there (01-indentation.xml …).</p>
      <p xml:lang="cs">Připraví jeden dokument pro web: odstraní odsazení, zajistí jedinečné xml:id a s
        nonbreaking-spaces označí jazyk prvků latin-match a vloží do textu pevné mezery. S debug-path se tam uloží
        každý mezivýsledek (01-indentation.xml …).</p>
    </p:documentation>
    <p:input port="source" />
    <p:output port="result" />
    <p:option name="debug-path" as="xs:string?" select="()" />
    <p:option name="base-uri" as="xs:anyURI" select="static-base-uri()" />
    <p:option name="nonbreaking-spaces" as="xs:boolean" required="true" />
    <p:option name="latin-match" as="xs:string?" />
    <p:option name="languages" as="xs:string+" required="true" />
    <p:option name="default-language" as="xs:string" required="true" />

    <bmw:remove-indentation />
    <bmw:store-debug file-name="01-indentation" base-uri="{$base-uri}">
      <p:with-option name="debug-path" select="$debug-path" />
    </bmw:store-debug>

    <bmw:make-ids-unique />
    <bmw:store-debug file-name="02-ids" base-uri="{$base-uri}">
      <p:with-option name="debug-path" select="$debug-path" />
    </bmw:store-debug>

    <p:choose>
      <p:when test="$nonbreaking-spaces">
        <bmw:mark-language language="la">
          <p:with-option name="match" select="$latin-match" />
        </bmw:mark-language>
        <bmw:store-debug file-name="03-language" base-uri="{$base-uri}">
          <p:with-option name="debug-path" select="$debug-path" />
        </bmw:store-debug>
        <bmw:nonbreaking-spaces default-language="{$default-language}">
          <p:with-option name="languages" select="$languages" />
        </bmw:nonbreaking-spaces>
        <bmw:store-debug file-name="04-nonbreaking-spaces" base-uri="{$base-uri}">
          <p:with-option name="debug-path" select="$debug-path" />
        </bmw:store-debug>
      </p:when>
      <p:otherwise>
        <p:identity />
      </p:otherwise>
    </p:choose>
  </p:declare-step>

  <!-- ===================================================================== -->
  <p:declare-step type="bmw:prepare-directory">
    <p:documentation>
      <p xml:lang="en">Prepares every *.xml of a directory by bmw:prepare-document and stores it under the same name
        into the output directory (created if missing). Returns a c:result with the stored URIs. With debug-path the
        intermediate results go to {debug-path}/{file name without .xml}/.</p>
      <p xml:lang="cs">Připraví každý *.xml adresáře krokem bmw:prepare-document a uloží ho pod stejným jménem do
        výstupního adresáře (chybí-li, vytvoří se). Vrátí c:result s uloženými URI. S debug-path jdou mezivýsledky
        do {debug-path}/{jméno souboru bez .xml}/.</p>
    </p:documentation>
    <p:output port="result" />
    <p:option name="debug-path" as="xs:string?" select="()" />
    <p:option name="base-uri" as="xs:anyURI" select="static-base-uri()" />
    <p:option name="input-directory-path" as="xs:string" required="true" />
    <p:option name="output-directory-path" as="xs:string" required="true" />
    <p:option name="nonbreaking-spaces" as="xs:boolean" required="true" />
    <p:option name="latin-match" as="xs:string?" />
    <p:option name="languages" as="xs:string+" required="true" />
    <p:option name="default-language" as="xs:string" required="true" />

    <p:variable name="input-uri" as="xs:string" select="p:urify($input-directory-path, $base-uri)" />
    <p:variable name="output-uri" as="xs:string" select="p:urify($output-directory-path, $base-uri)" />
    <p:variable name="debug" as="xs:boolean" select="$debug-path || '' ne ''" />

    <p:directory-list path="{$input-uri}" include-filter=".*\.xml$" max-depth="1" />
    <p:for-each>
      <p:with-input select="/c:directory/c:file" />
      <p:variable name="name" as="xs:string" select="/c:file/@name" />
      <p:load href="{$input-uri}/{$name}" />
      <bmw:prepare-document base-uri="{$base-uri}" nonbreaking-spaces="{$nonbreaking-spaces}"
        default-language="{$default-language}">
        <p:with-option name="debug-path"
          select="if ($debug) then $debug-path || '/' || replace($name, '\.xml$', '') else ()" />
        <p:with-option name="latin-match" select="$latin-match" />
        <p:with-option name="languages" select="$languages" />
      </bmw:prepare-document>
      <p:store href="{$output-uri}/{$name}"
        serialization="map { 'method' : 'xml', 'encoding' : 'UTF-8', 'indent' : false() }" />
      <p:identity>
        <p:with-input pipe="result-uri" />
      </p:identity>
    </p:for-each>
    <p:wrap-sequence wrapper="c:result" />
  </p:declare-step>

</p:library>
