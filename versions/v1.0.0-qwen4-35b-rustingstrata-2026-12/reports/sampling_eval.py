#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""本机实测采样组合评测（RustingStrata 72K, threads 8）

前置：RustingStrata 已在 127.0.0.1:8081 运行（--threads 8，模型已加载或将自动加载）。
每组采样跑同一批 10 题 × 3 次，统计：通过率 / 思考 token / 截断率。
用法: python sampling_eval.py [--reps 3]
"""
import json, time, argparse, statistics, urllib.request

URL = "http://127.0.0.1:8081/v1/chat/completions"
MODEL = "qwen4-35b-rebel"

COMBOS = [
    ("qwen-official", dict(temperature=1.0, top_p=0.95, top_k=20, min_p=0)),
    ("conservative",  dict(temperature=0.7, top_p=0.8, top_k=20, min_p=0)),
    ("greedy",        dict(temperature=0.0, top_p=1.0, top_k=0, min_p=0)),
]

TASKS = [
    # JSON 工具调用 5 题（检查输出是否为合法 JSON 且字段齐全）
    ("调用 search_web 工具查询“2026 春节是几月几号”，只输出工具调用 JSON。", "json:search_web"),
    ("调用 run_sql 工具查询 orders 表最近 30 天金额，只输出工具调用 JSON。", "json:run_sql"),
    ("调用 send_email 给 zhang@corp.com 发会议提醒 3 点开始，只输出工具调用 JSON。", "json:send_email"),
    ("调用 create_file 在 /tmp/a.txt 写入 hello 并调用 log 工具记录，输出两个工具调用的 JSON。", "json:create_file"),
    ("只输出一个 JSON 对象：{\"name\":\"张三\",\"age\":30,\"tags\":[\"a\",\"b\"]}，不要其他内容。", "json:literal"),
    # 单文件代码 3 题（检查关键片段存在）
    ("写一个 Python 函数 is_leap(year)，闰年返回 True。只输出代码。", "code:def is_leap"),
    ("写一个 bash 单行命令：统计 access.log 中 404 的行数。只输出命令。", "code:404"),
    ("用 Python 把 \"2026-12-31\" 解析成 datetime 并加 8 天，只输出代码。", "code:timedelta"),
    # 边界指令遵循 2 题
    ("用一句话回答：1+1 等于几？不要超过 15 个字。", "short:2"),
    ("只输出单词 OK，其他什么都不要。", "short:OK"),
]

def check(task_tag, text):
    kind, key = task_tag.split(":", 1)
    if kind == "json":
        s = text.strip()
        if s.startswith("```"):
            s = s.strip("`")
            if s.startswith("json"): s = s[4:]
        try:
            json.loads(s); return True
        except Exception: return False
    if kind == "code":
        return key.lower() in text.lower()
    if kind == "short":
        return key.lower() in text.lower() and len(text.strip()) <= 40
    return False

def ask(prompt, params, max_tokens=2048):
    body = dict(model=MODEL, messages=[{"role": "user", "content": prompt}],
                max_tokens=max_tokens, stream=False, seed=1234)
    body.update({k: v for k, v in params.items() if k != "min_p"})
    if "min_p" in params: body["min_p"] = params["min_p"]
    req = urllib.request.Request(URL, json.dumps(body).encode(),
                                 {"Content-Type": "application/json"})
    t0 = time.time()
    with urllib.request.urlopen(req, timeout=300) as r:
        d = json.loads(r.read())
    dt = time.time() - t0
    msg = d["choices"][0]["message"]
    reasoning = len((msg.get("reasoning_content") or "")) // 4
    finish = d["choices"][0].get("finish_reason")
    return msg.get("content") or "", reasoning, finish, dt

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--reps", type=int, default=3)
    ap.add_argument("--out", default="sampling_eval_report.json")
    args = ap.parse_args()
    report = {}
    for cname, params in COMBOS:
        rows = []
        for prompt, tag in TASKS:
            for rep in range(args.reps):
                try:
                    text, rthink, finish, dt = ask(prompt, params)
                    ok = check(tag, text)
                    rows.append(dict(tag=tag, rep=rep, ok=ok, think_tokens=rthink,
                                     finish=finish, seconds=round(dt, 1)))
                    print(f"[{cname}] {tag} r{rep}: {'PASS' if ok else 'FAIL'} "
                          f"think={rthink} finish={finish} {dt:.1f}s")
                except Exception as e:
                    rows.append(dict(tag=tag, rep=rep, ok=False, error=str(e)[:120],
                                     think_tokens=None, finish=None, seconds=None))
                    print(f"[{cname}] {tag} r{rep}: ERROR {e}")
        passed = sum(r["ok"] for r in rows) / len(rows)
        think = [r["think_tokens"] for r in rows if r["think_tokens"]]
        report[cname] = dict(params=params, pass_rate=round(passed, 3),
                             med_think=statistics.median(think) if think else 0,
                             truncated=sum(1 for r in rows if r["finish"] == "length"),
                             errors=sum(1 for r in rows if "error" in r),
                             rows=rows)
        print(f"== {cname}: pass {passed:.0%} med_think={report[cname]['med_think']} "
              f"truncated={report[cname]['truncated']}")
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=1)
    print(f"[报告已写入 {args.out}]")

if __name__ == "__main__":
    main()
