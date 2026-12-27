#!/bin/sh
# Build resources/mathjax.js, which turns TeX into MathML the way github.com
# does: the same MathJax version, TeX packages, limits and safe mode. The page
# lays out the MathML itself, as on GitHub.
#
# Maintainers only. The result is committed so that building the app needs
# neither Node nor a network connection.
set -eu

version=4.1.3
root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/resources/mathjax.js
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

npm install --prefix "$work" --ignore-scripts --no-audit --no-fund --silent \
	"@mathjax/src@$version" esbuild@0.25

# The package list is the one github.com loads. Its native-mhchem is not
# published, so the standard mhchem stands in for it.
cat >"$work/entry.js" <<'JS'
import {mathjax} from '@mathjax/src/js/mathjax.js';
import {TeX} from '@mathjax/src/js/input/tex.js';
import {CHTML} from '@mathjax/src/js/output/chtml.js';
import {liteAdaptor} from '@mathjax/src/js/adaptors/liteAdaptor.js';
import {RegisterHTMLHandler} from '@mathjax/src/js/handlers/html.js';
import {SafeHandler} from '@mathjax/src/js/ui/safe/SafeHandler.js';
import {SerializedMmlVisitor} from '@mathjax/src/js/core/MmlTree/SerializedMmlVisitor.js';
import {STATE} from '@mathjax/src/js/core/MathItem.js';
import '@mathjax/src/js/input/tex/base/BaseConfiguration.js';
import '@mathjax/src/js/input/tex/ams/AmsConfiguration.js';
import '@mathjax/src/js/input/tex/amscd/AmsCdConfiguration.js';
import '@mathjax/src/js/input/tex/boldsymbol/BoldsymbolConfiguration.js';
import '@mathjax/src/js/input/tex/braket/BraketConfiguration.js';
import '@mathjax/src/js/input/tex/bussproofs/BussproofsConfiguration.js';
import '@mathjax/src/js/input/tex/cancel/CancelConfiguration.js';
import '@mathjax/src/js/input/tex/cases/CasesConfiguration.js';
import '@mathjax/src/js/input/tex/centernot/CenternotConfiguration.js';
import '@mathjax/src/js/input/tex/color/ColorConfiguration.js';
import '@mathjax/src/js/input/tex/empheq/EmpheqConfiguration.js';
import '@mathjax/src/js/input/tex/enclose/EncloseConfiguration.js';
import '@mathjax/src/js/input/tex/extpfeil/ExtpfeilConfiguration.js';
import '@mathjax/src/js/input/tex/gensymb/GensymbConfiguration.js';
import '@mathjax/src/js/input/tex/mathtools/MathtoolsConfiguration.js';
import '@mathjax/src/js/input/tex/mhchem/MhchemConfiguration.js';
import '@mathjax/src/js/input/tex/noundefined/NoUndefinedConfiguration.js';
import '@mathjax/src/js/input/tex/upgreek/UpgreekConfiguration.js';
import '@mathjax/src/js/input/tex/unicode/UnicodeConfiguration.js';
import '@mathjax/src/js/input/tex/verb/VerbConfiguration.js';
import '@mathjax/src/js/input/tex/configmacros/ConfigMacrosConfiguration.js';
import '@mathjax/src/js/input/tex/tagformat/TagFormatConfiguration.js';
import '@mathjax/src/js/input/tex/textcomp/TextcompConfiguration.js';
import '@mathjax/src/js/input/tex/textmacros/TextMacrosConfiguration.js';

const packages = [
  'base', 'ams', 'amscd', 'boldsymbol', 'braket', 'bussproofs', 'cancel',
  'cases', 'centernot', 'color', 'empheq', 'enclose', 'extpfeil', 'gensymb',
  'mathtools', 'mhchem', 'noundefined', 'upgreek', 'unicode', 'verb',
  'configmacros', 'tagformat', 'textcomp', 'textmacros',
];

SafeHandler(RegisterHTMLHandler(liteAdaptor()));
const doc = mathjax.document('', {
  InputJax: new TeX({
    packages,
    maxMacros: 1000,
    mathtools: {legacycolonsymbols: true},
  }),
  // Never draws anything. bussproofs measures with it, as on GitHub.
  OutputJax: new CHTML(),
  safeOptions: {
    allow: {URLs: 'none', classes: 'none', cssIDs: 'none', styles: 'safe'},
    lengthMax: 2,
    safeStyles: {},
    styleLengths: {},
  },
});
const visitor = new SerializedMmlVisitor();

globalThis.texToMathML = (tex, display) =>
  visitor.visitTree(doc.convert(tex, {display, end: STATE.CONVERT}), doc);
JS

"$work/node_modules/.bin/esbuild" "$work/entry.js" --bundle --minify \
	--format=iife --target=safari15 --legal-comments=none \
	--banner:js="/* MathJax $version (https://www.mathjax.org) with mhchemParser by Martin Hensel, both under the Apache License 2.0. Built by scripts/update-mathjax.sh. */" \
	--log-level=warning --outfile="$out"
