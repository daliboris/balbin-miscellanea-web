<?xml version="1.0" encoding="UTF-8"?>
<!--
  Runs bmw:prepare-directory (src/xproc/prepare-data-xpc-lib.xpl): copies of _data prepared for the web.
  Called by Copy-Data / copy_data of scripts/lib.* (generate, upload-data) with absolute paths.
  Spouští bmw:prepare-directory: kopie _data připravené pro web. Volá ji Copy-Data / copy_data ze
  scripts/lib.* (generate, upload-data) s absolutními cestami.

  Morgana:   Morgana src/run/prepare-data.xpl -option:input-directory-path=../../_data/entities
               -option:output-directory-path=../../build/prepared/registers -option:nonbreaking-spaces=false
  Calabash:  xmlcalabash src/run/prepare-data.xpl output-directory-path=../../build/prepared/text
-->
<p:declare-step xmlns:p="http://www.w3.org/ns/xproc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema"
  xmlns:bmw="https://www.daliboris.cz/ns/xproc/balbin-miscellanea/web"
  version="3.0">

  <p:import href="../xproc/prepare-data-xpc-lib.xpl" />

  <p:documentation>
    <p xml:lang="en">Prepares every *.xml of input-directory-path for the web and stores it into
      output-directory-path (relative paths are relative to this file, src/run/). The result port lists the stored
      files.</p>
    <p xml:lang="cs">Připraví každý *.xml z input-directory-path pro web a uloží ho do output-directory-path
      (relativní cesty jsou vůči tomuto souboru, src/run/). Výstupní port vypíše uložené soubory.</p>
  </p:documentation>

  <p:output port="result" serialization="map { 'method' : 'xml', 'indent' : true() }" />

  <!-- folder with the input data / složka se vstupními daty -->
  <p:option name="input-directory-path" as="xs:string" select="'../../_data/text'" />
  <!-- folder for the prepared copies / složka pro připravené kopie -->
  <p:option name="output-directory-path" as="xs:string" select="'../../build/prepared/text'" />
  <!-- no-break spaces in the text (TEI text; false for the registers) / pevné mezery v textu (false pro rejstříky) -->
  <p:option name="nonbreaking-spaces" as="xs:boolean" select="true()" />
  <!-- XSLT pattern of the Latin elements without xml:lang (prefix tei); '' = none /
       vzor XSLT latinských prvků bez xml:lang (prefix tei); '' = žádné -->
  <p:option name="latin-match" as="xs:string" select="&quot;tei:bibl[@resp = '#bb']&quot;" />
  <!-- languages whose text gets no-break spaces / jazyky, jejichž text dostane pevné mezery -->
  <p:option name="languages" as="xs:string+" select="'cs'" />
  <!-- language of text without xml:lang / jazyk textu bez xml:lang -->
  <p:option name="default-language" as="xs:string" select="'cs'" />
  <!-- folder for intermediate results, empty = none / složka pro mezivýsledky, prázdná = žádné -->
  <p:option name="debug-path" as="xs:string?" select="()" />
  <p:option name="base-uri" as="xs:anyURI" select="static-base-uri()" />

  <bmw:prepare-directory base-uri="{$base-uri}"
    input-directory-path="{$input-directory-path}"
    output-directory-path="{$output-directory-path}"
    nonbreaking-spaces="{$nonbreaking-spaces}"
    default-language="{$default-language}">
    <p:with-option name="debug-path" select="$debug-path" />
    <p:with-option name="latin-match" select="$latin-match" />
    <p:with-option name="languages" select="$languages" />
  </bmw:prepare-directory>

</p:declare-step>
