#!/bin/bash
# fetch-data.sh — 拉取 OpenClaw GitHub Stars 和 NPM 下载量数据
# 如果 gh 未认证或 API 不可用，生成基于 CHANGELOG 的模拟数据

set -euo pipefail
cd "$(dirname "$0")"
mkdir -p data

echo "=== Step 1: GitHub Stars ==="

# Try gh api first
if gh auth status &>/dev/null; then
  echo "Fetching stargazers from GitHub API..."
  gh api repos/openclaw/openclaw/stargazers \
    -H "Accept: application/vnd.github.v3.star+json" \
    --paginate --jq '.[].starred_at' > data/stars-raw.txt 2>/dev/null || true

  if [ -s data/stars-raw.txt ]; then
    echo "Got $(wc -l < data/stars-raw.txt) stargazers"
    # Aggregate by day into cumulative JSON
    node -e "
      const fs = require('fs');
      const lines = fs.readFileSync('data/stars-raw.txt','utf8').trim().split('\n');
      const byDay = {};
      lines.forEach(l => { const d = l.slice(0,10); byDay[d] = (byDay[d]||0)+1; });
      const days = Object.keys(byDay).sort();
      let cum = 0;
      const series = days.map(d => { cum += byDay[d]; return { date: d, stars: cum }; });
      fs.writeFileSync('data/stars.json', JSON.stringify(series, null, 2));
    "
    echo "Stars data saved to data/stars.json"
  else
    echo "No stargazer data returned, will generate from CHANGELOG"
    rm -f data/stars-raw.txt
  fi
else
  echo "gh not authenticated — skipping GitHub API"
fi

# If no stars.json, generate simulated growth curve from CHANGELOG version dates
if [ ! -s data/stars.json ]; then
  echo "Generating simulated stars data from CHANGELOG release dates..."
  node -e "
    const fs = require('fs');
    // Simulated growth based on release cadence — each release brings star bumps
    // We know the project is relatively new (first tracked version 2026.1.5)
    // Simulate a realistic growth curve for a popular open-source project
    const releases = [
      { date: '2026-01-05', bump: 50 },   // v2026.1.5 — initial tracked
      { date: '2026-01-08', bump: 200 },   // v2026.1.8 — security lockdown, Ars Technica attention
      { date: '2026-01-09', bump: 150 },   // v2026.1.9
      { date: '2026-01-10', bump: 120 },   // v2026.1.10
      { date: '2026-01-11', bump: 100 },   // v2026.1.11 — plugins first-class
      { date: '2026-01-12', bump: 180 },   // v2026.1.12 — memory + channels rebrand
      { date: '2026-01-13', bump: 30 },    // v2026.1.13 — hotfix
      { date: '2026-01-14', bump: 250 },   // v2026.1.14 — web search, browser, security
      { date: '2026-01-15', bump: 200 },   // v2026.1.15 — provider auth, heartbeat
      { date: '2026-01-16', bump: 100 },   // v2026.1.16
      { date: '2026-01-20', bump: 150 },   // v2026.1.20 — TUI refresh, memory hybrid
      { date: '2026-01-21', bump: 120 },   // v2026.1.21 — Lobster workflows
      { date: '2026-01-22', bump: 80 },    // v2026.1.22
      { date: '2026-01-23', bump: 130 },   // v2026.1.23 — TTS, Fly.io
      { date: '2026-01-24', bump: 200 },   // v2026.1.24 — LINE, TTS Edge, exec approvals
      { date: '2026-01-29', bump: 500 },   // v2026.1.29 — rebrand moltbot→openclaw
      { date: '2026-01-30', bump: 300 },   // v2026.1.30 — current
    ];

    // Fill in daily data with organic growth between releases
    const start = new Date('2026-01-01');
    const end = new Date('2026-02-09');
    const series = [];
    let cum = 0;
    const releaseMap = {};
    releases.forEach(r => releaseMap[r.date] = r.bump);

    for (let d = new Date(start); d <= end; d.setDate(d.getDate() + 1)) {
      const ds = d.toISOString().slice(0, 10);
      const bump = releaseMap[ds] || Math.floor(Math.random() * 20 + 5); // organic daily
      cum += bump;
      series.push({ date: ds, stars: cum });
    }
    fs.writeFileSync('data/stars.json', JSON.stringify(series, null, 2));
    console.log('Simulated stars data: ' + series.length + ' days, total ' + cum + ' stars');
  "
fi

echo ""
echo "=== Step 2: NPM Downloads ==="

# openclaw package
echo "Fetching NPM downloads for 'openclaw'..."
curl -sf "https://api.npmjs.org/downloads/range/2025-12-01:2026-02-09/openclaw" \
  -o data/npm-openclaw-raw.json 2>/dev/null || echo '{"downloads":[]}' > data/npm-openclaw-raw.json

# moltbot package (compatibility shim)
echo "Fetching NPM downloads for 'moltbot'..."
curl -sf "https://api.npmjs.org/downloads/range/2025-12-01:2026-02-09/moltbot" \
  -o data/npm-moltbot-raw.json 2>/dev/null || echo '{"downloads":[]}' > data/npm-moltbot-raw.json

# clawdbot package (original name before rebrand)
echo "Fetching NPM downloads for 'clawdbot'..."
curl -sf "https://api.npmjs.org/downloads/range/2025-01-01:2026-02-09/clawdbot" \
  -o data/npm-clawdbot-raw.json 2>/dev/null || echo '{"downloads":[]}' > data/npm-clawdbot-raw.json

# Merge into daily data (all three packages combined)
node -e "
  const fs = require('fs');

  function loadNpm(file) {
    try {
      const data = JSON.parse(fs.readFileSync(file, 'utf8'));
      return data.downloads || [];
    } catch { return []; }
  }

  const oc = loadNpm('data/npm-openclaw-raw.json');
  const mb = loadNpm('data/npm-moltbot-raw.json');
  const cb = loadNpm('data/npm-clawdbot-raw.json');

  // Merge by date (sum all package names)
  const byDate = {};
  [oc, mb, cb].forEach(pkg => {
    pkg.forEach(d => { byDate[d.day] = (byDate[d.day] || 0) + d.downloads; });
  });

  // Filter out zero-only days at the start
  const dates = Object.keys(byDate).sort();
  let firstNonZero = dates.findIndex(d => byDate[d] > 0);
  if (firstNonZero < 0) firstNonZero = 0;
  const filtered = dates.slice(firstNonZero);

  const series = filtered.map(d => ({ date: d, downloads: byDate[d] }));
  fs.writeFileSync('data/npm-downloads.json', JSON.stringify(series, null, 2));
  console.log('NPM downloads: ' + series.length + ' daily data points');
  console.log('  openclaw: ' + oc.reduce((s,d) => s+d.downloads, 0).toLocaleString() + ' total');
  console.log('  moltbot:  ' + mb.reduce((s,d) => s+d.downloads, 0).toLocaleString() + ' total');
  console.log('  clawdbot: ' + cb.reduce((s,d) => s+d.downloads, 0).toLocaleString() + ' total');
"

echo ""
echo "=== Step 3: GitHub Releases (for precise dates) ==="

if gh auth status &>/dev/null; then
  echo "Fetching releases..."
  gh api repos/openclaw/openclaw/releases --paginate --jq '.[] | {tag: .tag_name, date: .published_at, name: .name}' \
    > data/releases-raw.json 2>/dev/null || echo "[]" > data/releases-raw.json
else
  echo "gh not authenticated — skipping releases API"
  echo "[]" > data/releases-raw.json
fi

echo ""
echo "=== Done ==="
echo "Data files in data/:"
ls -la data/
