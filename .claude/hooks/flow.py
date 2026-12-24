#!/usr/bin/env python3
"""Keep a Spec Kit feature in its phase order, on its branch and in its worktree.

The speckit-coordinator agent records progress here, and a PreToolUse hook on the Agent tool
runs `flow.py gate`, which refuses to start a phase agent out of order or in the wrong place.
State lives in .specify/flow.json, one per worktree and never committed.

  flow.py init [--feature-dir DIR] [--reset]   start tracking the current branch
  flow.py status                               show progress and what may run next
  flow.py start PHASE                          the gate's check, for a phase run without its agent
  flow.py complete PHASE [--no-critical]       check the phase's output and record it
  flow.py approve spec|plan|tasks              record the user's go-ahead
  flow.py gate                                 hook entry point, reads the hook input on stdin
"""

import argparse
import json
import os
import re
import subprocess
import sys

PHASES = [
    "specify", "clarify", "plan", "checklist", "tasks", "analyze", "implement", "converge",
]
# Approval -> the phase whose result the user approves.
APPROVALS = {"spec": "clarify", "plan": "checklist", "tasks": "analyze"}
# Phase -> the approval it needs before it starts.
NEEDS_APPROVAL = {"plan": "spec", "tasks": "plan", "implement": "tasks"}
# These may also run on a per-task branch (NNN-TXXX-description).
TASK_BRANCH_PHASES = ("implement", "converge")
AGENT_NAME = re.compile(r"^speckit-([a-z]+)-agent$")


class FlowError(Exception):
    """A rule was broken; the message tells the coordinator what to do."""


def git(cwd, *args):
    result = subprocess.run(
        ["git", "-C", cwd, *args], capture_output=True, text=True, check=False
    )
    if result.returncode != 0:
        raise FlowError(f"git {' '.join(args)} failed in {cwd}: {result.stderr.strip()}")
    return result.stdout.strip()


def worktree_root(cwd):
    return os.path.realpath(git(cwd, "rev-parse", "--show-toplevel"))


def current_branch(root):
    branch = git(root, "branch", "--show-current")
    if not branch:
        raise FlowError(f"{root} is on a detached HEAD, not on a feature branch.")
    return branch


def state_path(root):
    return os.path.join(root, ".specify", "flow.json")


def load(root):
    try:
        with open(state_path(root), encoding="utf-8") as handle:
            return json.load(handle)
    except FileNotFoundError:
        raise FlowError(
            f"No feature is being tracked in {root}. Move into the feature's worktree, "
            "then run `python3 .claude/hooks/flow.py init`."
        ) from None


def save(root, state):
    path = state_path(root)
    with open(path + ".tmp", "w", encoding="utf-8") as handle:
        json.dump(state, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    os.replace(path + ".tmp", path)


def read_text(path):
    try:
        with open(path, encoding="utf-8") as handle:
            text = handle.read()
    except FileNotFoundError:
        raise FlowError(f"{path} does not exist.") from None
    if not text.strip():
        raise FlowError(f"{path} is empty.")
    return text


# --- Rules -----------------------------------------------------------------------------------


def required_phases(root):
    """The phases this project has a skill for; the others are skipped."""
    return [
        phase
        for phase in PHASES
        if os.path.isfile(
            os.path.join(root, ".claude", "skills", f"speckit-{phase}", "SKILL.md")
        )
    ]


def is_task_branch(branch, feature_branch):
    number = re.match(r"\d{8}-\d{6}|\d{3,}", feature_branch)
    return bool(number and re.match(re.escape(number.group()) + r"-T\d+-", branch))


def check_place(root, state, phase):
    if root != os.path.realpath(state["worktree"]):
        raise FlowError(f"Wrong worktree: {root}. This feature lives in {state['worktree']}.")
    branch = current_branch(root)
    allowed = branch == state["branch"] or (
        phase in TASK_BRANCH_PHASES and is_task_branch(branch, state["branch"])
    )
    if not allowed:
        raise FlowError(f"Wrong branch: {branch}. Phase {phase} runs on {state['branch']}.")
    if phase != "specify":
        check_feature_json(root, state)


def check_feature_json(root, state):
    """Spec Kit's scripts find the feature through feature.json, so it must point here."""
    path = os.path.join(root, ".specify", "feature.json")
    try:
        actual = json.loads(read_text(path)).get("feature_directory") or ""
    except json.JSONDecodeError as error:
        raise FlowError(f"{path} is not valid JSON: {error}") from None
    expected = os.path.realpath(os.path.join(root, state["feature_dir"]))
    if os.path.realpath(os.path.join(root, actual)) != expected:
        raise FlowError(
            f"{path} points to '{actual}', but this feature is in '{state['feature_dir']}'."
        )


def check_order(root, state, phase):
    before = PHASES[: PHASES.index(phase)]
    required = required_phases(root)
    missing = [p for p in before if p in required and p not in state["done"]]
    if missing:
        raise FlowError(f"Phase {phase} cannot start yet: {missing[0]} is not complete.")
    approval = NEEDS_APPROVAL.get(phase)
    if approval and approval not in state["approved"]:
        raise FlowError(
            f"Phase {phase} cannot start yet: the user has not approved the {approval}. "
            f"Ask them, then run `python3 .claude/hooks/flow.py approve {approval}`."
        )


def reset_from(state, phase, keep_phase=False):
    """Forget the later phases and approvals: they were built on the previous result."""
    index = PHASES.index(phase)
    state["done"] = [
        p for p in state["done"] if PHASES.index(p) < index or (keep_phase and p == phase)
    ]
    state["started"] = [p for p in state["started"] if PHASES.index(p) <= index]
    state["approved"] = [
        a for a in state["approved"] if PHASES.index(APPROVALS[a]) < index
    ]


# --- Checks on what a phase produced ---------------------------------------------------------


def placeholders(text):
    text = re.sub(r"<!--.*?-->", "", text, flags=re.S)
    found = re.findall(r"\[[^\[\]\n]{4,}\](?!\()", text)
    return {token for token in found if not token.startswith("[NEEDS CLARIFICATION")}


def check_filled_in(root, feature_dir, name):
    text = read_text(os.path.join(feature_dir, f"{name}.md"))
    template = os.path.join(root, ".specify", "templates", f"{name}-template.md")
    if os.path.isfile(template):
        left = sorted(placeholders(text) & placeholders(read_text(template)))
        if left:
            raise FlowError(f"{name}.md still has template placeholders: {', '.join(left[:5])}")
    return text


def check_checklist(root, feature_dir):
    """At least one checklist besides requirements.md, which Specify writes itself."""
    directory = os.path.join(feature_dir, "checklists")
    names = sorted(os.listdir(directory)) if os.path.isdir(directory) else []
    names = [name for name in names if name.endswith(".md") and name != "requirements.md"]
    if not names:
        raise FlowError(f"{directory} has no checklist besides requirements.md.")
    template = os.path.join(root, ".specify", "templates", "checklist-template.md")
    unfilled = placeholders(read_text(template)) if os.path.isfile(template) else set()
    for name in names:
        text = read_text(os.path.join(directory, name))
        if not re.search(r"^\s*- \[[ xX]\] CHK\d+\b", text, flags=re.M):
            raise FlowError(f"{name} has no items of the form `- [ ] CHK001 ...`.")
        left = sorted(placeholders(text) & unfilled)
        if left:
            raise FlowError(f"{name} still has template placeholders: {', '.join(left[:5])}")


def task_lines(feature_dir):
    text = read_text(os.path.join(feature_dir, "tasks.md"))
    tasks = re.findall(r"^\s*- \[([ xX])\] (T\d+)\b", text, flags=re.M)
    if not tasks:
        raise FlowError("tasks.md has no tasks of the form `- [ ] T001 ...`.")
    return tasks


def check_output(root, state, phase, no_critical):
    feature_dir = os.path.join(root, state["feature_dir"])
    if phase == "specify":
        check_filled_in(root, feature_dir, "spec")
    elif phase == "clarify":
        if "[NEEDS CLARIFICATION" in check_filled_in(root, feature_dir, "spec"):
            raise FlowError("spec.md still has [NEEDS CLARIFICATION] markers.")
    elif phase == "plan":
        check_filled_in(root, feature_dir, "plan")
    elif phase == "checklist":
        check_checklist(root, feature_dir)
    elif phase == "tasks":
        task_lines(feature_dir)
    elif phase == "analyze":
        # Analyze writes no file, so the coordinator has to vouch for its report.
        if not no_critical:
            raise FlowError(
                "Pass --no-critical once the analyze report has no critical findings. "
                "Otherwise fix them in the phase that owns them and analyze again."
            )
    else:
        open_tasks = [task for mark, task in task_lines(feature_dir) if mark == " "]
        if open_tasks:
            raise FlowError(f"tasks.md still has open tasks: {', '.join(open_tasks)}.")


# --- Commands --------------------------------------------------------------------------------


def cmd_init(root, args):
    branch = current_branch(root)
    git_dir = git(root, "rev-parse", "--path-format=absolute", "--git-dir")
    common_dir = git(root, "rev-parse", "--path-format=absolute", "--git-common-dir")
    if os.path.realpath(git_dir) == os.path.realpath(common_dir):
        raise FlowError(f"{root} is the main checkout. A feature needs its own worktree.")
    feature_dir = os.path.normpath(args.feature_dir or os.path.join("specs", branch))
    if os.path.isabs(feature_dir) or feature_dir.split(os.sep)[0] == "..":
        raise FlowError("--feature-dir must be a path inside the worktree.")
    if os.path.isfile(state_path(root)) and not args.reset:
        state = load(root)
        same = (state["branch"], state["feature_dir"]) == (branch, feature_dir)
        if same and os.path.realpath(state["worktree"]) == root:
            print("Already tracked; keeping the recorded progress.")
            return cmd_status(root, args)
        raise FlowError(
            f"This worktree already tracks {state['branch']} ({state['feature_dir']}). "
            "Ask the user before replacing it with --reset."
        )
    save(
        root,
        {
            "branch": branch,
            "worktree": root,
            "feature_dir": feature_dir,
            "started": [],
            "done": [],
            "approved": [],
        },
    )
    print(f"Tracking {branch} in {root} ({feature_dir}).")


def start(root, phase):
    if phase not in PHASES:
        raise FlowError(f"Unknown phase: {phase}.")
    state = load(root)
    check_place(root, state, phase)
    check_order(root, state, phase)
    reset_from(state, phase)
    if phase not in state["started"]:
        state["started"].append(phase)
    save(root, state)


def cmd_start(root, args):
    start(root, args.phase)
    print(f"{args.phase} may run.")


def cmd_complete(root, args):
    phase = args.phase
    state = load(root)
    check_place(root, state, phase)
    check_order(root, state, phase)
    if phase not in state["started"]:
        raise FlowError(f"Phase {phase} was never started, so it cannot be complete.")
    check_output(root, state, phase, args.no_critical)
    reset_from(state, phase, keep_phase=True)
    if phase not in state["done"]:
        state["done"].append(phase)
    save(root, state)
    print(f"{phase} is complete.")


def cmd_approve(root, args):
    state = load(root)
    phase = APPROVALS[args.what]
    check_place(root, state, phase)
    required = required_phases(root)
    missing = [
        p
        for p in PHASES[: PHASES.index(phase) + 1]
        if p in required and p not in state["done"]
    ]
    if missing:
        raise FlowError(f"Nothing to approve yet: {missing[0]} is not complete.")
    if args.what not in state["approved"]:
        state["approved"].append(args.what)
    save(root, state)
    print(f"The user's approval of the {args.what} is recorded.")


def cmd_status(root, _args):
    state = load(root)
    print(f"branch:      {state['branch']} (now on {current_branch(root)})")
    print(f"worktree:    {state['worktree']}")
    print(f"feature dir: {state['feature_dir']}")
    print(f"done:        {', '.join(state['done']) or '-'}")
    print(f"approved:    {', '.join(state['approved']) or '-'}")
    for phase in required_phases(root):
        if phase in state["done"]:
            continue
        try:
            check_place(root, state, phase)
            check_order(root, state, phase)
            print(f"next:        {phase}")
        except FlowError as error:
            print(f"next:        {phase} (blocked: {error})")
        return
    print("next:        nothing, every phase is complete")


def cmd_gate():
    """Exit 0 lets the call through; exit 2 blocks it and shows stderr to Claude."""
    try:
        data = json.load(sys.stdin)
        agent = (data.get("tool_input") or {}).get("subagent_type") or ""
        match = AGENT_NAME.match(agent)
        if match:
            # cwd follows Claude into the worktree; CLAUDE_PROJECT_DIR does not.
            start(worktree_root(data["cwd"]), match.group(1))
    except FlowError as error:
        print(f"Spec Kit flow: {error}", file=sys.stderr)
        return 2
    except Exception as error:  # pylint: disable=broad-except
        # Any other exit code would let the call through, so fail closed.
        print(f"Spec Kit flow: the check itself failed: {error!r}", file=sys.stderr)
        return 2
    return 0


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    commands = parser.add_subparsers(dest="command", required=True)
    init = commands.add_parser("init")
    init.add_argument("--feature-dir")
    init.add_argument("--reset", action="store_true")
    commands.add_parser("status")
    commands.add_parser("start").add_argument("phase", choices=PHASES)
    complete = commands.add_parser("complete")
    complete.add_argument("phase", choices=PHASES)
    complete.add_argument("--no-critical", action="store_true")
    commands.add_parser("approve").add_argument("what", choices=list(APPROVALS))
    commands.add_parser("gate")
    args = parser.parse_args()

    if args.command == "gate":
        return cmd_gate()
    handlers = {
        "init": cmd_init,
        "status": cmd_status,
        "start": cmd_start,
        "complete": cmd_complete,
        "approve": cmd_approve,
    }
    try:
        handlers[args.command](worktree_root(os.getcwd()), args)
    except FlowError as error:
        print(f"Spec Kit flow: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
