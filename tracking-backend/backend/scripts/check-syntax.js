/* eslint-disable no-console */
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const root = path.resolve(__dirname, '..');
const dirs = ['src', 'seed', 'tests'];
const files = [];

const walk = (dir) => {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) walk(full);
    else if (entry.name.endsWith('.js')) files.push(full);
  }
};

dirs.forEach((d) => {
  const full = path.join(root, d);
  if (fs.existsSync(full)) walk(full);
});

let failed = 0;
for (const file of files) {
  try {
    execFileSync(process.execPath, ['--check', file], { stdio: 'pipe' });
  } catch (err) {
    failed += 1;
    console.error(`SYNTAX ERROR in ${path.relative(root, file)}:\n${err.stderr.toString()}`);
  }
}

if (failed > 0) {
  process.exit(1);
}
console.log(`Syntax check passed for ${files.length} JS files.`);
