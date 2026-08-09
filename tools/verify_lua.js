#!/usr/bin/env node
// JARVIS static Luau syntax verifier.
// Parses a .lua file (and any embedded [=[ ... ]=] long-bracket source blocks
// declared as { Path = ..., Kind = ..., Source = [=[ ... ]=] } entries) with
// luaparse (Lua 5.1/5.2/5.3 grammar — code must use a Luau-safe subset: no +=,
// no continue, no `::` casts). Usage: node tools/verify_lua.js <file>
// Requires: npm install luaparse  (run inside the repo root's tools/ folder or set LUA_PARSE_PATH)
const fs = require('fs');

const file = process.argv[2];
const luaparsePath = process.env.LUA_PARSE_PATH || '/tmp/luaparse/node_modules/luaparse';
const luaparse = require(luaparsePath);

const src = fs.readFileSync(file, 'utf8');
let failures = 0;

function parse(name, code) {
  try {
    luaparse.parse(code, { luaVersion: '5.3', locations: false });
    console.log(`  PASS  ${name}`);
  } catch (e) {
    failures++;
    console.log(`  FAIL  ${name}: ${e.message}`);
    const line = e.lineNumber || 0;
    if (line > 0) {
      const ls = code.split('\n');
      for (let i = Math.max(0, line - 2); i < Math.min(ls.length, line + 1); i++) {
        console.log(`        ${i + 1}: ${ls[i]}`);
      }
    }
  }
}

console.log(`== Plugin file ==`);
parse(file.split(/[\\/]/).pop(), src);

const blocks = [];
const re = /(\[=\[)([\s\S]*?)(\]=])/g;
let m;
while ((m = re.exec(src)) !== null) {
  blocks.push(m[2]);
}
const pathRe = /\{\s*Path\s*=\s*\{([^}]*)\},\s*Kind\s*=\s*"(\w+)"/g;
const meta = [];
let pm;
while ((pm = pathRe.exec(src)) !== null) {
  meta.push({ path: pm[1].replace(/"/g, '').trim(), kind: pm[2] });
}

console.log(`\n== Embedded sources: ${blocks.length} long-bracket block(s), ${meta.length} SOURCES entries ==`);
let hazards = 0;
blocks.forEach((b, i) => {
  const name = meta[i] ? `[${meta[i].kind}] ${meta[i].path}` : `block #${i + 1}`;
  if (b.includes(']=]') || b.includes('[=[')) {
    console.log(`  HAZARD ${name}: nested long-bracket delimiter`);
    hazards++;
  }
  parse(name, b);
});

console.log(`\n== Result: ${failures} syntax failure(s), ${hazards} delimiter hazard(s) ==`);
process.exit(failures + hazards > 0 ? 1 : 0);
