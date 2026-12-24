"""Tests for flow.py. Run: python3 .claude/hooks/test_flow.py"""

import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True

FLOW = os.path.join(os.path.dirname(os.path.abspath(__file__)), "flow.py")
BRANCH = "008-foo"
SKILLS = [
    "specify", "clarify", "plan", "checklist", "tasks", "analyze", "implement", "converge",
]


class FlowTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.main = os.path.join(os.path.realpath(temp.name), "main")
        self.tree = os.path.join(os.path.realpath(temp.name), "tree")
        os.mkdir(self.main)
        self.git("init", "-q", "-b", "main")
        for skill in SKILLS:
            self.write(f".claude/skills/speckit-{skill}/SKILL.md", "x", self.main)
        self.write(".specify/templates/spec-template.md", "# [FEATURE NAME]\n", self.main)
        self.write(".specify/templates/plan-template.md", "# [FEATURE]\n", self.main)
        self.write(".specify/templates/checklist-template.md", "# [CHECKLIST TYPE]\n", self.main)
        self.git("add", "-A")
        self.git("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "x")
        self.git("worktree", "add", "-q", "-b", BRANCH, self.tree)

    def git(self, *args, cwd=None):
        subprocess.run(["git", "-C", cwd or self.main, *args], check=True, capture_output=True)

    def write(self, path, text, root=None):
        path = os.path.join(root or self.tree, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)

    def flow(self, *args, cwd=None, stdin=None):
        return subprocess.run(
            [sys.executable, FLOW, *args],
            cwd=cwd or self.tree, input=stdin, capture_output=True, text=True, check=False,
        )

    def ok(self, *args, **kwargs):
        result = self.flow(*args, **kwargs)
        self.assertEqual(result.returncode, 0, result.stderr)
        return result.stdout

    def refused(self, text, *args, **kwargs):
        result = self.flow(*args, **kwargs)
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn(text, result.stderr)

    def gate(self, agent, cwd=None):
        data = {"cwd": cwd or self.tree, "tool_input": {"subagent_type": agent}}
        return self.flow("gate", cwd=self.main, stdin=json.dumps(data))

    def allowed(self, phase, cwd=None):
        result = self.gate(f"speckit-{phase}-agent", cwd)
        self.assertEqual(result.returncode, 0, result.stderr)

    def blocked(self, phase, text, cwd=None):
        result = self.gate(f"speckit-{phase}-agent", cwd)
        self.assertEqual(result.returncode, 2, result.stdout)
        self.assertIn(text, result.stderr)

    def run_until(self, last):
        """Go through the real order, stopping after `last` is complete and approved."""
        self.ok("init")
        for phase in SKILLS:
            self.allowed(phase)
            if phase == "specify":
                self.write(f"specs/{BRANCH}/spec.md", "# Foo\n")
                self.write(".specify/feature.json",
                           json.dumps({"feature_directory": f"specs/{BRANCH}"}))
            elif phase == "plan":
                self.write(f"specs/{BRANCH}/plan.md", "# Foo\n")
            elif phase == "checklist":
                self.write(f"specs/{BRANCH}/checklists/ux.md", "- [ ] CHK001 Is it clear?\n")
            elif phase == "tasks":
                self.write(f"specs/{BRANCH}/tasks.md", "- [ ] T001 Do it\n")
            elif phase == "implement":
                self.write(f"specs/{BRANCH}/tasks.md", "- [x] T001 Do it\n")
            self.ok("complete", phase, *(["--no-critical"] if phase == "analyze" else []))
            approval = {"clarify": "spec", "checklist": "plan", "analyze": "tasks"}.get(phase)
            if approval:
                self.ok("approve", approval)
            if phase == last:
                return

    def test_whole_flow(self):
        self.run_until("converge")
        self.assertIn("every phase is complete", self.ok("status"))

    def test_other_agents_pass(self):
        for agent in ("Explore", "", "speckit-coordinator"):
            self.assertEqual(self.gate(agent, "/").returncode, 0)

    def test_blocked_before_init(self):
        self.blocked("specify", "No feature is being tracked")

    def test_init_refuses_main_checkout(self):
        self.refused("main checkout", "init", cwd=self.main)

    def test_init_refuses_directory_outside_worktree(self):
        self.refused("inside the worktree", "init", "--feature-dir", "../x")

    def test_init_again_keeps_progress(self):
        self.run_until("specify")
        self.assertIn("done:        specify", self.ok("init"))
        self.refused("already tracks", "init", "--feature-dir", "specs/other")

    def test_skipping_clarify_is_blocked(self):
        self.run_until("specify")
        self.blocked("plan", "clarify is not complete")

    def test_complete_needs_a_started_phase(self):
        self.run_until("specify")
        self.refused("never started", "complete", "clarify")

    def test_plan_needs_approval(self):
        self.run_until("specify")
        self.allowed("clarify")
        self.refused("clarify is not complete", "approve", "spec")
        self.ok("complete", "clarify")
        self.blocked("plan", "not approved the spec")

    def test_wrong_branch_and_worktree(self):
        self.run_until("specify")
        self.blocked("clarify", "No feature is being tracked", cwd=self.main)
        self.git("switch", "-qc", "other", cwd=self.tree)
        self.blocked("clarify", "Wrong branch")

    def test_subdirectory_of_worktree(self):
        self.run_until("specify")
        self.allowed("clarify", cwd=os.path.join(self.tree, "specs"))

    def test_task_branch_only_for_implementation(self):
        self.run_until("analyze")
        self.git("switch", "-qc", "008-T001-do-it", cwd=self.tree)
        self.blocked("plan", "Wrong branch")
        self.allowed("implement")
        self.git("switch", "-qc", "009-T001-do-it", cwd=self.tree)
        self.blocked("implement", "Wrong branch")

    def test_feature_json_must_match(self):
        self.run_until("specify")
        self.write(".specify/feature.json", '{"feature_directory": "specs/007-bar"}')
        self.blocked("clarify", "points to 'specs/007-bar'")

    def test_placeholders_and_markers(self):
        self.ok("init")
        self.allowed("specify")
        self.write(".specify/feature.json", json.dumps({"feature_directory": f"specs/{BRANCH}"}))
        self.write(f"specs/{BRANCH}/spec.md", "# [FEATURE NAME]\n")
        self.refused("placeholders", "complete", "specify")
        self.write(f"specs/{BRANCH}/spec.md", "# Foo\n[NEEDS CLARIFICATION: size?]\n")
        self.ok("complete", "specify")
        self.allowed("clarify")
        self.refused("NEEDS CLARIFICATION", "complete", "clarify")

    def test_analyze_needs_no_critical(self):
        self.run_until("tasks")
        self.allowed("analyze")
        self.refused("--no-critical", "complete", "analyze")

    def test_rerunning_a_phase_resets_later_ones(self):
        self.run_until("analyze")
        self.allowed("plan")
        self.blocked("tasks", "plan is not complete")
        self.ok("complete", "plan")
        self.blocked("tasks", "checklist is not complete")
        self.allowed("checklist")
        self.ok("complete", "checklist")
        self.blocked("tasks", "not approved the plan")

    def test_completing_again_resets_later_ones(self):
        self.run_until("analyze")
        self.ok("complete", "clarify")
        self.blocked("plan", "not approved the spec")

    def test_converge_loops_back_to_implement(self):
        self.run_until("implement")
        self.allowed("converge")
        self.write(f"specs/{BRANCH}/tasks.md", "- [x] T001 Do it\n- [ ] T002 More\n")
        self.refused("T002", "complete", "converge")
        self.allowed("implement")
        self.refused("T002", "complete", "implement")
        self.blocked("converge", "implement is not complete")

    def test_checklist_needs_earlier_phases(self):
        self.run_until("specify")
        self.blocked("checklist", "clarify is not complete")

    def test_tasks_need_the_checklist(self):
        self.run_until("plan")
        self.refused("checklist is not complete", "approve", "plan")
        self.blocked("tasks", "checklist is not complete")

    def test_checklist_output(self):
        self.run_until("plan")
        self.allowed("checklist")
        folder = f"specs/{BRANCH}/checklists"
        self.refused("no checklist besides", "complete", "checklist")
        self.write(f"{folder}/requirements.md", "- [x] CHK001 Built in\n")
        self.refused("no checklist besides", "complete", "checklist")
        self.write(f"{folder}/ux.md", "# UX\n")
        self.refused("no items", "complete", "checklist")
        self.write(f"{folder}/ux.md", "# [CHECKLIST TYPE]\n- [ ] CHK001 Is it clear?\n")
        self.refused("placeholders", "complete", "checklist")
        self.write(f"{folder}/ux.md", "# UX\n- [ ] CHK001 Is it clear? [Clarity]\n")
        self.ok("complete", "checklist")

    def test_phase_without_a_skill_is_not_required(self):
        self.run_until("specify")
        os.remove(os.path.join(self.tree, ".claude/skills/speckit-clarify/SKILL.md"))
        self.ok("approve", "spec")
        self.allowed("plan")

    def test_gate_fails_closed(self):
        self.assertEqual(self.flow("gate", stdin="not json").returncode, 2)
        self.ok("init")
        self.write(".specify/flow.json", "{}")
        self.blocked("specify", "the check itself failed")


if __name__ == "__main__":
    unittest.main()
