#!/usr/bin/env python3
"""Documentation budget and link check for the entry documents.

Usage:
    python tools/check_docs_budget.py            # size budgets only
    python tools/check_docs_budget.py --links    # also check relative links and anchors

Exit code is 1 when any budget is exceeded or any link is broken, so it can be run at
the end of a task. Budgets keep the entry documents readable in one tool read (about
46 KB) and keep historical feeds in the archive directories.
"""
import re
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parent.parent
KB = 1024

# (path, max KB, why)
BUDGETS = [
    ("00_新线程必读_当前进度与下一步.md", 12, "状态入口应一次读完"),
    ("AGENTS.md", 8, "每次自动加载"),
    ("README.md", 60, "只写运行、验证、生成工具与架构"),
    ("PROJECT_PROGRESS.md", 400, "超出时把较早条目按半月移入 docs/progress-archive/"),
    ("docs/02_专题路线图_后续设计任务.md", 45, "只保留专题总表与待调整事项"),
    ("docs/03_文档导航_按任务查阅.md", 45, "只保留阅读顺序与资料入口"),
]
ENTRY_MAX_BYTES = 1536  # per PROGRESS entry (about 500 Chinese characters); advisory only
ENTRY_CHECKED = 5

SINGLE_SCRIPT = re.compile(r"run_t01\.ps1\s+-Script\s+['\"]?res://((?:tests|tools)/[\w./-]+\.gd)\b", re.I)
LINK = re.compile(r"\]\(([^)\s]+)")
HEADING = re.compile(r"^#{1,6}\s+(.*?)\s*#*\s*$")
HTML_ANCHOR = re.compile(r'<a\s+(?:id|name)=["\']([^"\']+)["\']', re.IGNORECASE)


def slug(title: str) -> str:
    title = re.sub(r"`", "", title).strip().lower()
    title = re.sub(r"[^\w\s-]", "", title)
    return re.sub(r"\s", "-", title)


def anchors_of(path: Path):
    result = set()
    in_code = False
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.lstrip().startswith("```"):
            in_code = not in_code
            continue
        if in_code:
            continue
        m = HEADING.match(line)
        if m:
            result.add(slug(m.group(1)))
        for am in HTML_ANCHOR.finditer(line):
            result.add(am.group(1).lower())
    return result


def check_budgets() -> int:
    bad = 0
    for rel, limit, why in BUDGETS:
        p = ROOT / rel
        if not p.exists():
            print(f"缺失  {rel}")
            bad += 1
            continue
        size = p.stat().st_size
        flag = "超出" if size > limit * KB else "正常"
        print(f"{flag}  {rel}: {size / KB:.0f} KB / {limit} KB（{why}）")
        bad += size > limit * KB
    text = (ROOT / "PROJECT_PROGRESS.md").read_text(encoding="utf-8")
    parts = re.split(r"(?m)^(?=## )", text)[1:]
    for part in parts[:ENTRY_CHECKED]:
        n = len(part.encode("utf-8"))
        if n > ENTRY_MAX_BYTES:
            title = part.splitlines()[0][:50]
            print(f"提示  PROGRESS 条目 {n} 字节 > {ENTRY_MAX_BYTES}，建议把细节移到 artifacts/ 或设计文档：{title}")
    return bad


def check_links(files) -> int:
    bad = 0
    cache = {}
    for rel in files:
        p = ROOT / rel
        text = p.read_text(encoding="utf-8")
        in_code = False
        for no, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("```"):
                in_code = not in_code
                continue
            if rel == "README.md":
                for target in SINGLE_SCRIPT.findall(line):
                    if not (ROOT / target).is_file():
                        print(f"命令目标缺失  {rel}:{no} -> {target}")
                        bad += 1
            if in_code:
                continue
            for m in LINK.finditer(line):
                target = m.group(1)
                if re.match(r"(https?:|file:|mailto:|data:)", target):
                    continue
                path_part, _, frag = target.partition("#")
                dest = p if not path_part else (p.parent / unquote(path_part)).resolve()
                if not dest.exists():
                    print(f"断链  {rel}:{no} -> {target}")
                    bad += 1
                    continue
                if frag and dest.suffix == ".md":
                    if dest not in cache:
                        cache[dest] = anchors_of(dest)
                    if slug(unquote(frag)) not in cache[dest] and unquote(frag).lower() not in cache[dest]:
                        print(f"锚点  {rel}:{no} -> {target}")
                        bad += 1
    return bad


def main() -> int:
    bad = check_budgets()
    if "--links" in sys.argv:
        files = [r for r, _, _ in BUDGETS] + ["docs/progress-archive/INDEX.md"]
        bad += check_links(files)
    print("通过" if not bad else f"共 {bad} 项需处理")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
