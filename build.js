#!/usr/bin/env node
// build.js — 将 data/*.json 注入 index.html 模板，生成最终可视化页面

const fs = require('fs');
const path = require('path');

const ROOT = __dirname;
const DATA_DIR = path.join(ROOT, 'data');
const TEMPLATE = path.join(ROOT, 'index.html');
const OUTPUT = path.join(ROOT, 'dist', 'index.html');

// Ensure output dir
fs.mkdirSync(path.join(ROOT, 'dist'), { recursive: true });

// Load data files
function loadJSON(filename, fallback) {
  const filepath = path.join(DATA_DIR, filename);
  try {
    return JSON.parse(fs.readFileSync(filepath, 'utf8'));
  } catch (e) {
    console.warn(`Warning: Could not load ${filename}, using fallback: ${e.message}`);
    return fallback;
  }
}

const stars = loadJSON('stars.json', []);
const npm = loadJSON('npm-downloads.json', []);
const events = loadJSON('events.json', []);
const contributors = loadJSON('contributors.json', []);

console.log(`Data loaded:`);
console.log(`  Stars:        ${stars.length} data points`);
console.log(`  NPM:          ${npm.length} weeks`);
console.log(`  Events:       ${events.length} events`);
console.log(`  Contributors: ${contributors.length} top contributors`);

// Read template
let html = fs.readFileSync(TEMPLATE, 'utf8');

// Inject data
html = html.replace(
  /const STARS_DATA = \/\*__STARS_DATA__\*\/\[\];/,
  `const STARS_DATA = ${JSON.stringify(stars)};`
);
html = html.replace(
  /const NPM_DATA = \/\*__NPM_DATA__\*\/\[\];/,
  `const NPM_DATA = ${JSON.stringify(npm)};`
);
html = html.replace(
  /const EVENTS_DATA = \/\*__EVENTS_DATA__\*\/\[\];/,
  `const EVENTS_DATA = ${JSON.stringify(events)};`
);
html = html.replace(
  /const CONTRIBUTORS_DATA = \/\*__CONTRIBUTORS_DATA__\*\/\[\];/,
  `const CONTRIBUTORS_DATA = ${JSON.stringify(contributors)};`
);

// Inject build date
const buildDate = new Date().toISOString().slice(0, 19).replace('T', ' ');
html = html.replace('<!--BUILD_DATE-->', buildDate);

// Write output
fs.writeFileSync(OUTPUT, html, 'utf8');

const sizeKB = (fs.statSync(OUTPUT).size / 1024).toFixed(1);
console.log(`\nOutput: dist/index.html (${sizeKB} KB)`);
console.log('Done! Open dist/index.html in a browser to view.');
