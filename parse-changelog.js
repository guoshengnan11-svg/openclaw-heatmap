#!/usr/bin/env node
// parse-changelog.js — 提取精选关键事件 + 贡献者
// 只保留真正影响热度的转折点，不是所有 highlight 都塞进去

const fs = require('fs');
const path = require('path');

const CHANGELOG_PATH = '/opt/homebrew/lib/node_modules/openclaw/CHANGELOG.md';
const DATA_DIR = path.join(__dirname, 'data');

if (!fs.existsSync(DATA_DIR)) fs.mkdirSync(DATA_DIR, { recursive: true });

const content = fs.readFileSync(CHANGELOG_PATH, 'utf8');
const lines = content.split('\n');

// ============================================================
// 1. 只保留 7 个关键转折点（手动精选，对应 NPM 数据的拐点）
// ============================================================

const events = [
  {
    date: '2026-01-05',
    title: '首个追踪版本 v2026.1.5',
    description: '新增 image model、agent tools，项目开始被关注',
    type: 'release'
  },
  {
    date: '2026-01-08',
    title: 'DM 默认锁定 + 安全大改',
    description: '入站 DM 默认锁定，修复了所有人都能私聊 bot 的安全隐患。Ars Technica 同期报道了相关风险，引发社区关注',
    type: 'breaking'
  },
  {
    date: '2026-01-12',
    title: '向量记忆搜索 + channels 重构',
    description: 'chat providers 重命名为 channels，新增 vector memory search，Moonshot Kimi K2 支持',
    type: 'release'
  },
  {
    date: '2026-01-14',
    title: 'Web 搜索 + 浏览器控制 + 安全审计',
    description: 'web_search/web_fetch 工具、Chrome 扩展接管、安全审计扩展、channel 插件系统',
    type: 'release'
  },
  {
    date: '2026-01-20',
    title: 'TUI 大改 + 混合记忆搜索',
    description: 'TUI 语法高亮、会话选择器、BM25+向量混合搜索、Nostr/Matrix 频道',
    type: 'release'
  },
  {
    date: '2026-01-24',
    title: 'LINE 频道 + TTS + 执行审批',
    description: 'LINE 消息 API、Edge TTS 免密回退、chat 内 /approve 审批流。下载量开始爆发',
    type: 'release'
  },
  {
    date: '2026-01-29',
    title: '品牌重塑: clawdbot → openclaw',
    description: 'NPM 包名和 CLI 从 clawdbot 改为 openclaw，扩展迁移到 @openclaw/* scope。网关认证模式 "none" 移除',
    type: 'rebrand'
  },
];

// ============================================================
// 2. 提取贡献者 (Thanks @username)
// ============================================================

const contributorMap = {};
const thanksRegex = /[Tt]hanks?\s+@(\w[\w-]*)/g;
let currentVersion = null;

for (const line of lines) {
  const versionMatch = line.match(/^## (\d{4}\.\d+\.\d+(?:-\d+)?)\s*$/);
  if (versionMatch) {
    currentVersion = versionMatch[1];
    continue;
  }
  if (!currentVersion) continue;

  let match;
  while ((match = thanksRegex.exec(line)) !== null) {
    const username = match[1];
    if (!contributorMap[username]) contributorMap[username] = [];
    const parts = currentVersion.split(/[.-]/);
    const date = `${parts[0]}-${parts[1].padStart(2, '0')}-${parts[2].padStart(2, '0')}`;
    if (!contributorMap[username].some(e => e.version === currentVersion)) {
      contributorMap[username].push({ version: currentVersion, date });
    }
  }
}

const contributors = Object.entries(contributorMap)
  .map(([username, contributions]) => ({
    username,
    count: contributions.length,
    firstDate: contributions.sort((a, b) => a.date.localeCompare(b.date))[0].date,
    lastDate: contributions[contributions.length - 1].date,
  }))
  .sort((a, b) => b.count - a.count)
  .slice(0, 10);

// ============================================================
// 3. 输出
// ============================================================

fs.writeFileSync(path.join(DATA_DIR, 'events.json'), JSON.stringify(events, null, 2));
console.log(`Events: ${events.length} key milestones`);

fs.writeFileSync(path.join(DATA_DIR, 'contributors.json'), JSON.stringify(contributors, null, 2));
console.log(`Contributors: ${Object.keys(contributorMap).length} total, top 10 saved`);
contributors.forEach((c, i) => {
  console.log(`  ${i + 1}. @${c.username} — ${c.count} versions (${c.firstDate} ~ ${c.lastDate})`);
});
