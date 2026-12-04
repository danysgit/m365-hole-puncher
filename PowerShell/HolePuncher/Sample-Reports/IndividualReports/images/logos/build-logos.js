// Regenerates the auto-generated product-logo block at the end of scripts/Utils.js
// Sources/versions used for each file are recorded in LOGOS-NOTICE.md.
// from the files in this folder. Run: node build-logos.js
const fs = require('fs'), path = require('path');
const files = { aad: 'aad.svg', exo: 'exo.png', powerbi: 'powerbi.svg', powerplatform: 'powerplatform.svg',
                securitysuite: 'securitysuite.png', sharepoint: 'sharepoint.png', teams: 'teams.png' };
const mime = { '.svg': 'image/svg+xml', '.png': 'image/png' };
const map = {};
for (const [k, f] of Object.entries(files)) {
    const buf = fs.readFileSync(path.join(__dirname, f));
    map[k] = `data:${mime[path.extname(f)]};base64,${buf.toString('base64')}`;
}
const BEGIN = '// BEGIN GENERATED LOGOS', END = '// END GENERATED LOGOS';
const block = `${BEGIN} (images/logos/build-logos.js; do not edit by hand)
const PRODUCT_LOGOS = ${JSON.stringify(map)};
${END}`;
const up = path.join(__dirname, '..', '..', 'scripts', 'Utils.js');
let t = fs.readFileSync(up, 'utf8');
const s = t.indexOf(BEGIN), e = t.indexOf(END);
if (s >= 0) t = t.slice(0, s) + block + t.slice(e + END.length);
else t = t.trimEnd() + '\n\n' + block + '\n';
fs.writeFileSync(up, t);
