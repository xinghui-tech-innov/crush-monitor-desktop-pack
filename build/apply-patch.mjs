// 幂等地给 shared/parser.ts 打上「斜杠日期」补丁。
// 用法：node apply-patch.mjs <path/to/shared/parser.ts>
// Windows runner 上没有 patch 命令，所以用 node 做。
import { readFileSync, writeFileSync } from "node:fs";

const file = process.argv[2];
if (!file) {
  console.error("usage: node apply-patch.mjs <parser.ts>");
  process.exit(1);
}

const FROM =
  "/^\\d{4}年\\d{1,2}月\\d{1,2}日\\s+\\d{1,2}:\\d{2}(?::\\d{2})?$/.test(next)";
const TO =
  "/^(?:\\d{4}年\\d{1,2}月\\d{1,2}日|\\d{4}[-/]\\d{1,2}[-/]\\d{1,2})\\s+\\d{1,2}:\\d{2}(?::\\d{2})?$/.test(next)";

let s = readFileSync(file, "utf8");

if (s.includes(TO)) {
  console.log("    补丁已存在，跳过");
  process.exit(0);
}
if (!s.includes(FROM)) {
  console.log("    未找到匹配模式，跳过（上游可能已改）");
  process.exit(0);
}

writeFileSync(file, s.replace(FROM, TO));
console.log("    已应用斜杠日期补丁");
