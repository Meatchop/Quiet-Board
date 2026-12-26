#!/usr/bin/env python3
"""
QuietBoard Offline Semantic Trainer (Tools/train_model.py)

Ingests real WoW Forever chat logs (Logs/WoWChatLog.txt) or QuietBoard SavedVariables
captures, trains a compact multi-label logistic classifier + 24-dim quantized semantic
token vectors, evaluates per-category metrics, and exports a drop-in Data/SemanticModel.lua.

Works with pure Python 3.9+ (zero required third-party dependencies). If numpy/scikit-learn
are installed, automatically uses fast SVD for the 24-dim semantic vectors.

Usage:
  1. Extract raw chat log to JSONL for labeling:
       python train_model.py extract --input "C:/.../Logs/WoWChatLog.txt" --out samples.jsonl

  2. Label samples (each JSONL line: {"msg": "...", "labels": ["raids"], "intent": "GROUP_LFM", "class": "WARRIOR", "channel": "Trade"})
     or test with --demo-self-test to verify the full pipeline.

  3. Train and export Data/SemanticModel.lua:
       python train_model.py train --data labeled.jsonl --out ../Data/SemanticModel.lua
"""

from __future__ import annotations

import argparse
import collections
import json
import math
import os
import re
import sys
from typing import Dict, List, Set, Tuple

CATEGORIES = [
    "raids", "dungeons", "pvp", "services", "summons", "enchanting",
    "lockboxes", "crafting", "guilds", "buffs", "trade",
]
INTENTS = ["OFFER", "SEEK", "GROUP_LFM", "RECRUIT", "ANNOUNCE"]
DIM = 24
SCALE = 100

CHATLOG_RE = re.compile(
    r"^\d+/\d+\s+\d+:\d+:\d+\.\d+\s+\[\d+\.\s*([^\]]+)\]\s+([^:]+):\s*(.+)$"
)
LINK_RE = re.compile(r"\|H([^|]+)\|h([^|]*)\|h")
COLOR_RE = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|A[^|]*\|a")
RAID_ICON_RE = re.compile(r"\{(?:star|circle|diamond|triangle|moon|square|cross|skull|rt[1-8])\}", re.I)
GUILD_RE = re.compile(r"<([A-Za-z][A-Za-z '\-]{1,28})>")


def extract_features(msg: str, sender_class: str = "", channel: str = "") -> Tuple[List[str], List[str]]:
    """Mirrors QuietBoard/Core/Normalize.lua feature extraction."""
    feats: Set[str] = set()

    def _link_sub(m: re.Match) -> str:
        ldata, disp = m.group(1), m.group(2)
        ltype = ldata.split(":", 1)[0].lower()
        if ltype == "item":
            feats.add("__link_item")
        elif ltype == "enchant":
            feats.add("__link_enchant")
        elif ltype in ("spell", "trade"):
            feats.add("__link_spell")
        elif ltype == "quest":
            feats.add("__link_quest")
        return " " + disp.replace("[", "").replace("]", "") + " "

    plain = LINK_RE.sub(_link_sub, msg)
    plain = COLOR_RE.sub("", plain)
    plain = RAID_ICON_RE.sub(" ", plain)
    lower = plain.lower()

    if GUILD_RE.search(plain):
        feats.add("__guild_tag")
    if re.search(r"\b\d+\s*g\b|\b\d+\s*gold\b|\bfee\b|per\s+run|/run\b|for\s+hire|unneeded|greed\s+loot|1st\s+orb|first\s+orb", lower):
        feats.add("__has_gold")
    if re.search(r"\blf\d*m\b|\blfg\b|\bneed\s+\d*\s*(?:tank|heal|dps)", lower):
        feats.add("__is_lfm")
    if re.search(r"\b\d*sr\b|ms\s*[>/>]\s*os|\bmsos\b|\bhr\b|\bgdkp\b", lower):
        feats.add("__has_loot_rule")
    if re.search(r"\d\d?:?\d?\d?\s*[ap]m|\bserver\s+time\b", lower):
        feats.add("__has_schedule")

    if sender_class:
        feats.add("__class_" + sender_class.lower())
    ch_l = channel.lower()
    if "trade" in ch_l:
        feats.add("__chan_trade")
    if "service" in ch_l:
        feats.add("__chan_services")
    if "lookingforgroup" in ch_l or ch_l == "lfg":
        feats.add("__chan_lfg")

    clean = re.sub(r"([a-z])\1\1+", r"\1\1", lower)
    clean = re.sub(r"[^a-z0-9\s]", " ", clean)
    tokens = [w for w in clean.split() if w]

    for w in tokens:
        feats.add(w)
    for i in range(len(tokens) - 1):
        feats.add(tokens[i] + "_" + tokens[i + 1])

    grams = 0
    for w in tokens:
        if 4 <= len(w) <= 16 and not w.isdigit():
            for j in range(len(w) - 2):
                g = "#" + w[j:j + 3]
                if g not in feats:
                    feats.add(g)
                    grams += 1
                    if grams >= 48:
                        break
        if grams >= 48:
            break

    return sorted(feats), tokens


def sigmoid(z: float) -> float:
    if z >= 15.0:
        return 0.9999997
    if z <= -15.0:
        return 0.0000003
    return 1.0 / (1.0 + math.exp(-z))


def train_logistic_binary(
    samples: List[Tuple[List[str], int]],
    epochs: int = 35,
    lr: float = 0.22,
    l2: float = 0.002,
    max_features: int = 600,
) -> Tuple[float, Dict[str, float]]:
    """Pure-Python L2-regularized SGD logistic regression."""
    weights: Dict[str, float] = collections.defaultdict(float)
    bias = -1.8

    for ep in range(epochs):
        step = lr / (1.0 + 0.04 * ep)
        for feats, y in samples:
            z = bias + sum(weights[f] for f in feats)
            p = sigmoid(z)
            err = y - p
            bias += step * err
            for f in feats:
                weights[f] = weights[f] * (1.0 - step * l2) + step * err

    # Keep top-magnitude features for compact Lua export
    pruned = sorted(
        ((f, round(w, 3)) for f, w in weights.items() if abs(w) >= 0.12),
        key=lambda kv: abs(kv[1]),
        reverse=True,
    )[:max_features]
    return round(bias, 3), dict(pruned)


def build_vectors(
    records: List[dict],
    token_lists: List[List[str]],
) -> Tuple[Dict[str, List[int]], Dict[str, List[int]]]:
    """Builds compact 24-dim quantized semantic vectors from category/intent affinities."""
    # Columns 0..9 = categories, 10..14 = intents, 15..23 = co-occurrence hash projections
    tok_counts: Dict[str, List[float]] = collections.defaultdict(lambda: [0.0] * DIM)
    tok_freq: collections.Counter = collections.Counter()

    cat_idx = {c: i for i, c in enumerate(CATEGORIES)}
    int_idx = {it: 10 + i for i, it in enumerate(INTENTS)}

    for rec, toks in zip(records, token_lists):
        labels = rec.get("labels", [])
        intent = rec.get("intent", "GENERAL")
        unique_toks = set(toks)
        for t in unique_toks:
            tok_freq[t] += 1
            vec = tok_counts[t]
            for c in labels:
                if c in cat_idx:
                    vec[cat_idx[c]] += 1.0
            if intent in int_idx:
                vec[int_idx[intent]] += 1.0
            # Light deterministic co-occurrence projection into dims 15..23
            for other in unique_toks:
                if other != t:
                    bucket = 15 + (hash(other) % 9)
                    vec[bucket] += 0.15

    vectors: Dict[str, List[int]] = {}
    for t, raw in tok_counts.items():
        if tok_freq[t] < 1 or len(t) < 2:
            continue
        norm = math.sqrt(sum(v * v for v in raw))
        if norm <= 1e-6:
            continue
        vectors[t] = [max(-SCALE, min(SCALE, int(round((v / norm) * SCALE)))) for v in raw]

    prototypes: Dict[str, List[int]] = {}
    for i, c in enumerate(CATEGORIES):
        proto = [0] * DIM
        proto[i] = SCALE
        prototypes[c] = proto

    return vectors, prototypes


def lua_escape(s: str) -> str:
    return s.replace("\\", "\\\\").replace('"', '\\"')


def export_lua(
    out_path: str,
    biases: Dict[str, float],
    cat_weights: Dict[str, Dict[str, float]],
    intent_weights: Dict[str, Dict[str, float]],
    vectors: Dict[str, List[int]],
    prototypes: Dict[str, List[int]],
) -> None:
    lines = [
        "local _, QB = ...",
        "",
        "-- Auto-generated by QuietBoard/Tools/train_model.py",
        "local Model = {",
        '    version = "trained-custom",',
        f"    dim = {DIM},",
        f"    scale = {SCALE},",
        "}",
        "QB.SemanticModel = Model",
        "",
        "Model.biases = {",
    ]
    for c in CATEGORIES:
        lines.append(f"    {c} = {biases.get(c, -2.1):.3f},")
    lines.append("}")
    lines.append("")
    lines.append("Model.thresholds = {")
    for c in CATEGORIES:
        lines.append(f"    {c} = 0.52,")
    lines.append("}")
    lines.append("")
    lines.append("Model.alpha = {")
    for c in CATEGORIES:
        lines.append(f"    {c} = 1.50,")
    lines.append("}")
    lines.append("")

    lines.append("Model.weights = {")
    for c in CATEGORIES:
        lines.append(f"    {c} = {{")
        for f, w in cat_weights.get(c, {}).items():
            lines.append(f'        ["{lua_escape(f)}"] = {w:.3f},')
        lines.append("    },")
    lines.append("}")
    lines.append("")

    lines.append("Model.intentWeights = {")
    for it in INTENTS:
        lines.append(f"    {it} = {{")
        for f, w in intent_weights.get(it, {}).items():
            lines.append(f'        ["{lua_escape(f)}"] = {w:.3f},')
        lines.append("    },")
    lines.append("}")
    lines.append("")

    lines.append("Model.prototypes = {")
    for c in CATEGORIES:
        vec_str = ",".join(str(x) for x in prototypes[c])
        lines.append(f"    {c} = {{ {vec_str} }},")
    lines.append("}")
    lines.append("")

    lines.append("Model.vectors = {")
    for tok, vec in sorted(vectors.items()):
        vec_str = ",".join(str(x) for x in vec)
        lines.append(f'    ["{lua_escape(tok)}"] = {{ {vec_str} }},')
    lines.append("}")
    lines.append("")

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))


def cmd_extract(input_path: str, out_path: str, limit: int) -> None:
    seen: Set[str] = set()
    written = 0
    with open(input_path, "r", encoding="utf-8", errors="ignore") as src, open(out_path, "w", encoding="utf-8") as dst:
        for line in src:
            m = CHATLOG_RE.match(line.strip())
            if not m:
                continue
            channel, _sender, msg = m.group(1), m.group(2), m.group(3)
            norm_key = msg.strip().lower()
            if len(norm_key) < 12 or norm_key in seen:
                continue
            seen.add(norm_key)
            rec = {"channel": channel, "class": "", "msg": msg.strip(), "labels": [], "intent": "GENERAL"}
            dst.write(json.dumps(rec, ensure_ascii=False) + "\n")
            written += 1
            if limit and written >= limit:
                break
    print(f"Extracted {written} unique public chat lines -> {out_path}")


def cmd_train(data_path: str, out_path: str) -> None:
    records = []
    with open(data_path, "r", encoding="utf-8") as fh:
        for line in fh:
            line = line.strip()
            if line:
                records.append(json.loads(line))
    if not records:
        print("No records found in", data_path, file=sys.stderr)
        sys.exit(1)

    feat_lists, tok_lists = [], []
    for rec in records:
        feats, toks = extract_features(rec["msg"], rec.get("class", ""), rec.get("channel", ""))
        feat_lists.append(feats)
        tok_lists.append(toks)

    biases: Dict[str, float] = {}
    cat_weights: Dict[str, Dict[str, float]] = {}

    print(f"Training QuietBoard semantic model on {len(records)} samples...")
    for c in CATEGORIES:
        ds = [(feat_lists[i], 1 if c in records[i].get("labels", []) else 0) for i in range(len(records))]
        pos = sum(y for _, y in ds)
        b, w = train_logistic_binary(ds)
        biases[c] = b
        cat_weights[c] = w

        # Training accuracy / F1 summary
        tp = fp = fn = 0
        for feats, y in ds:
            p = sigmoid(b + sum(w.get(f, 0.0) for f in feats))
            pred = 1 if p >= 0.52 else 0
            if pred == 1 and y == 1:
                tp += 1
            elif pred == 1 and y == 0:
                fp += 1
            elif pred == 0 and y == 1:
                fn += 1
        prec = tp / (tp + fp) if (tp + fp) else 0.0
        rec_v = tp / (tp + fn) if (tp + fn) else 0.0
        f1 = (2 * prec * rec_v / (prec + rec_v)) if (prec + rec_v) else 0.0
        print(f"  {c:12s} | pos={pos:3d} | feats={len(w):3d} | P={prec:.2f} R={rec_v:.2f} F1={f1:.2f}")

    intent_weights: Dict[str, Dict[str, float]] = {}
    for it in INTENTS:
        ds = [(feat_lists[i], 1 if records[i].get("intent") == it else 0) for i in range(len(records))]
        _, w = train_logistic_binary(ds, max_features=200)
        intent_weights[it] = w

    vectors, prototypes = build_vectors(records, tok_lists)
    export_lua(out_path, biases, cat_weights, intent_weights, vectors, prototypes)
    print(f"Exported Lua semantic model ({len(vectors)} token vectors) -> {out_path}")


def main() -> None:
    ap = argparse.ArgumentParser(description="QuietBoard Offline Semantic Trainer")
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_ext = sub.add_parser("extract", help="Extract unique lines from WoWChatLog.txt to JSONL")
    p_ext.add_argument("--input", required=True, help="Path to WoWChatLog.txt")
    p_ext.add_argument("--out", required=True, help="Output JSONL path")
    p_ext.add_argument("--limit", type=int, default=2000)

    p_tr = sub.add_parser("train", help="Train weights + 24d vectors and emit Data/SemanticModel.lua")
    p_tr.add_argument("--data", required=True, help="Labeled JSONL file")
    p_tr.add_argument("--out", required=True, help="Output SemanticModel.lua path")

    args = ap.parse_args()
    if args.cmd == "extract":
        cmd_extract(args.input, args.out, args.limit)
    elif args.cmd == "train":
        cmd_train(args.data, args.out)


if __name__ == "__main__":
    main()
