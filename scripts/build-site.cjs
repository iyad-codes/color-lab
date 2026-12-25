// Cloudflare Pages build. Copy only the files needed by the browser.
const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '..');
const output = path.join(root, 'dist');
fs.mkdirSync(output, { recursive: true });
for (const file of ['index.html', 'checkout.html', 'site-config.js', 'supabase.js', 'SUPABASE-LICENSE.txt']) {
  fs.copyFileSync(path.join(root, file), path.join(output, file));
}
console.log('Prepared public site in dist/');
