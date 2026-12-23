#!/usr/bin/env python3
"""Report which models a Claude Code session used, with tokens and estimated cost.

  usage.py --last          one line for the subagent that worked most recently
  usage.py                 a Markdown table: every phase, the coordinator and the total
  usage.py --session ID    another session instead of the current one

Reads the transcripts Claude Code keeps under ~/.claude/projects. Cost is an estimate at the
Claude API list prices below; on a subscription it is not what you are charged.
"""

import argparse
import glob
import json
import os
import re
import sys

# USD per million tokens: input, 5m cache write, 1h cache write, cache read, output.
# https://platform.claude.com/docs/en/about-claude/pricing, read 2026-12-23.
PRICES = {
    "claude-fable-5-2": (8, 10, 16, 0.20, 40),
    "claude-fable-5-1": (10, 12.5, 20, 0.25, 50),
    "claude-fable-5": (10, 12.5, 20, 1, 50),
    "claude-opus-5-6": (4, 5, 8, 0.20, 20),
    "claude-opus-5-5": (4, 5, 8, 0.20, 20),
    "claude-opus-5": (5, 6.25, 10, 0.50, 25),
    "claude-opus-4-8": (5, 6.25, 10, 0.50, 25),
    "claude-sonnet-5-6": (2, 2.5, 4, 0.10, 10),
    "claude-sonnet-5-5": (2, 2.5, 4, 0.10, 10),
    "claude-sonnet-5": (2, 2.5, 4, 0.20, 10),
    "claude-sonnet-4-6": (3, 3.75, 6, 0.30, 15),
    "claude-haiku-5-5": (0.10, 0.125, 0.20, 0.01, 0.50),
    "claude-haiku-4-5": (1, 1.25, 2, 0.10, 5),
}
# Haiku 5.5 costs five times as much when a request's prompt is over 100,000 tokens.
LONG_PROMPT = {"claude-haiku-5-5": (100_000, 5)}
FAST_MULTIPLIER = 2
US_ONLY_MULTIPLIER = 1.1
WEB_SEARCH_USD = 0.01
# Row order in the table; any other subagent goes between the phases and the coordinator.
ORDER = ["specify", "clarify", "plan", "checklist", "tasks", "analyze", "implement", "converge"]


class Total:
    """Token counts and cost, added up over requests."""

    def __init__(self):
        self.input = self.cache_write = self.cache_read = self.output = 0
        self.cost = 0.0
        self.unpriced = set()

    @property
    def tokens(self):
        return self.input + self.cache_write + self.cache_read + self.output

    def add_request(self, model, usage):
        plain = usage.get("input_tokens") or 0
        write = usage.get("cache_creation_input_tokens") or 0
        read = usage.get("cache_read_input_tokens") or 0
        output = usage.get("output_tokens") or 0
        self.input += plain
        self.cache_write += write
        self.cache_read += read
        self.output += output

        prices = PRICES.get(re.sub(r"-\d{8}$", "", model))
        if not prices:
            self.unpriced.add(model)
            return
        write_1h = (usage.get("cache_creation") or {}).get("ephemeral_1h_input_tokens") or 0
        counts = (plain, write - write_1h, write_1h, read, output)
        cost = sum(count * price for count, price in zip(counts, prices)) / 1_000_000
        threshold, multiplier = LONG_PROMPT.get(model, (0, 1))
        if plain + write + read > threshold:
            cost *= multiplier
        if usage.get("speed") == "fast":
            cost *= FAST_MULTIPLIER
        if usage.get("inference_geo") == "us":
            cost *= US_ONLY_MULTIPLIER
        searches = (usage.get("server_tool_use") or {}).get("web_search_requests") or 0
        self.cost += cost + searches * WEB_SEARCH_USD

    def add(self, other):
        for name in ("input", "cache_write", "cache_read", "output", "cost"):
            setattr(self, name, getattr(self, name) + getattr(other, name))
        self.unpriced |= other.unpriced

    def cost_text(self):
        if self.unpriced and not self.cost:
            return "unknown"
        return f"${self.cost:.2f}" + (" + unknown" if self.unpriced else "")


def read_models(path, seen):
    """Usage per model in one transcript.

    A response is written as one line per content block, each repeating the usage of the whole
    response, so every message id counts once.
    """
    responses = {}
    with open(path, encoding="utf-8") as handle:
        for line in handle:
            try:
                entry = json.loads(line)
            except json.JSONDecodeError:
                continue  # the line being written right now
            message = entry.get("message")
            if entry.get("type") != "assistant" or not isinstance(message, dict):
                continue
            model, usage = message.get("model"), message.get("usage")
            if usage and model and model != "<synthetic>" and message.get("id") not in seen:
                responses[message.get("id")] = (model, usage)
    seen.update(responses)
    models = {}
    for model, usage in responses.values():
        models.setdefault(model, Total()).add_request(model, usage)
    return models


def label(path):
    try:
        with open(path[: -len(".jsonl")] + ".meta.json", encoding="utf-8") as handle:
            agent = json.load(handle).get("agentType") or "subagent"
    except (OSError, json.JSONDecodeError):
        return "subagent"
    phase = re.match(r"^speckit-(.+)-agent$", agent)
    return phase.group(1) if phase else agent


def find(projects, session):
    main = glob.glob(os.path.join(projects, "*", f"{session}.jsonl"))
    agents = glob.glob(os.path.join(projects, "*", session, "subagents", "**", "*.jsonl"),
                       recursive=True)
    return main, sorted(agents, key=os.path.getmtime)


def short(count):
    if count >= 999_950:
        return f"{count / 1_000_000:.2f}M"
    return f"{count / 1000:.1f}k" if count >= 1000 else str(count)


def last_lines(agents):
    models = read_models(agents[-1], set())
    return [
        f"{label(agents[-1])} | {model} | {short(t.tokens)} tokens "
        f"(input {short(t.input)}, cache write {short(t.cache_write)}, "
        f"cache read {short(t.cache_read)}, output {short(t.output)}) | ~{t.cost_text()}"
        for model, t in models.items()
    ]


def table(main, agents):
    seen, rows, total = set(), {}, Total()
    for name, paths in (("coordinator", main), (None, agents)):
        for path in paths:
            for model, usage in read_models(path, seen).items():
                row = rows.setdefault((name or label(path), model), [0, Total()])
                row[0] += 1
                row[1].add(usage)
                total.add(usage)

    def position(item):
        name = item[0][0]
        if name in ORDER:
            return ORDER.index(name)
        return len(ORDER) + (name == "coordinator")

    ordered = sorted(rows.items(), key=position)
    lines = [
        "| Phase | Model | Runs | Input | Cache write | Cache read | Output | Cost |",
        "|---|---|--:|--:|--:|--:|--:|--:|",
    ]
    for (name, model), (runs, t) in ordered:
        lines.append(
            f"| {name} | {model} | {runs if name != 'coordinator' else ''} | {short(t.input)} "
            f"| {short(t.cache_write)} | {short(t.cache_read)} | {short(t.output)} "
            f"| {t.cost_text()} |"
        )
    lines.append(
        f"| **Total** | | | {short(total.input)} | {short(total.cache_write)} "
        f"| {short(total.cache_read)} | {short(total.output)} | **{total.cost_text()}** |"
    )
    if total.unpriced:
        lines += ["", f"No price is known for: {', '.join(sorted(total.unpriced))}."]
    return lines


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--last", action="store_true")
    parser.add_argument("--session", default=os.environ.get("CLAUDE_CODE_SESSION_ID"))
    args = parser.parse_args()
    if not args.session:
        print("No session: CLAUDE_CODE_SESSION_ID is not set, pass --session.", file=sys.stderr)
        return 1
    config = os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude")
    main_paths, agents = find(os.path.join(config, "projects"), args.session)
    if not (agents if args.last else main_paths + agents):
        what = "subagent" if args.last else "transcript"
        print(f"No {what} found for session {args.session}.", file=sys.stderr)
        return 1
    print("\n".join(last_lines(agents) if args.last else table(main_paths, agents)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
