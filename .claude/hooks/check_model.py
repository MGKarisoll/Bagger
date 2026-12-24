#!/usr/bin/env python3
"""Refuse every tool call of a Spec Kit phase agent that runs on the wrong model.

A PreToolUse hook. SubagentStart can't block, so the check sits in front of the agent's first
tool call: until it passes, the agent can't read, write or run anything. The model that really
answered (from the agent's transcript) must be the one named in .claude/agents/<agent>.md.
Exit 0 lets the call through; exit 2 blocks it and shows stderr to the agent.
"""

import glob
import json
import os
import re
import sys

AGENTS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "agents")
AGENT_NAME = re.compile(r"^speckit-[a-z]+-agent$")


def expected_model(agent):
    """The `model:` of the agent's definition, or None if it names none."""
    with open(os.path.join(AGENTS, f"{agent}.md"), encoding="utf-8") as handle:
        frontmatter = handle.read().split("---", 2)[1]
    match = re.search(r"^model:\s*[\"']?([^\s\"'#]+)", frontmatter, flags=re.M)
    return None if not match or match.group(1) == "inherit" else match.group(1)


def actual_model(transcript_path, session, agent_id):
    """The model of the agent's first response, else the one it was started with."""
    # The session's project folder can change when it moves into a worktree, so look in all.
    projects = os.path.dirname(os.path.dirname(transcript_path))
    folder = os.path.join(glob.escape(projects), "*", session, "subagents", "**")
    for path in glob.glob(os.path.join(folder, f"*{agent_id}.jsonl"), recursive=True):
        with open(path, encoding="utf-8") as handle:
            for line in handle:
                try:
                    entry = json.loads(line)
                except json.JSONDecodeError:
                    continue  # the line being written right now
                model = (entry.get("message") or {}).get("model")
                if entry.get("type") == "assistant" and model and model != "<synthetic>":
                    return model
    for path in glob.glob(os.path.join(folder, f"*{agent_id}.meta.json"), recursive=True):
        with open(path, encoding="utf-8") as handle:
            return json.load(handle).get("model")
    return None


def same_model(expected, actual):
    actual = re.sub(r"-\d{8}$", "", actual)
    expected = re.sub(r"(-\d{8})?(\[1m\])?$", "", expected)
    if expected.startswith("claude-"):
        return actual == expected
    return actual.startswith(f"claude-{expected}-")  # an alias such as `opus`


def main():
    try:
        data = json.load(sys.stdin)
        agent = data.get("agent_type") or ""
        # Without agent_id this is the main session, not a subagent.
        if not AGENT_NAME.match(agent) or not data.get("agent_id"):
            return 0
        expected = expected_model(agent)
        if not expected:
            return 0
        actual = actual_model(data["transcript_path"], data["session_id"], data["agent_id"])
        if actual and same_model(expected, actual):
            return 0
        problem = f"{agent} must run on {expected}, but runs on {actual or 'an unknown model'}."
    except Exception as error:  # pylint: disable=broad-except
        # Any other exit code would let the call through, so fail closed.
        problem = f"the check itself failed: {error!r}."
    print(
        f"Spec Kit model check: {problem} Every tool call is blocked. Do no part of the task: "
        "stop now and return this message to the coordinator.",
        file=sys.stderr,
    )
    return 2


if __name__ == "__main__":
    sys.exit(main())
