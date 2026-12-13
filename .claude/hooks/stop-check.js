#!/usr/bin/env node
// Stop hook: before Claude ends a turn, checks that the exported app data still matches index.html
// when the web data or iOS-only strings changed. Exit 2 keeps Claude working with the reason.
'use strict';
const { execSync } = require('child_process');
const path = require('path');
let input = '';
process.stdin.on('data', d => (input += d));
process.stdin.on('end', () => {
  let ev = {};
  try { ev = JSON.parse(input); } catch {}
  if (ev.stop_hook_active) process.exit(0); // already continued once because of this hook: don't loop
  const root = process.env.CLAUDE_PROJECT_DIR || process.cwd();
  if (!require('fs').existsSync(path.join(root, 'tools', 'export_data.js'))) process.exit(0);
  const sh = cmd => execSync(cmd, { cwd: root, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
  let changed = '';
  try { changed = sh('git status --porcelain'); } catch { process.exit(0); }
  const relevant = /(index\.html|ios\/AppStrings\.json|tools\/export_data\.js|ios\/Carnivinion\/Resources\/)/;
  if (!relevant.test(changed)) process.exit(0);
  try {
    sh('node ' + JSON.stringify(path.join('tools', 'export_data.js')) + ' --check');
  } catch (e) {
    const out = String((e.stdout || '') + (e.stderr || '')).trim().split('\n').slice(-5).join('\n');
    process.stderr.write('Export check failed – run `node tools/export_data.js`, then `--check` again:\n' + out + '\n');
    process.exit(2);
  }
  process.exit(0);
});
