"""Tests for check_model.py. Run: python3 .claude/hooks/test_check_model.py"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True

HOOK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "check_model.py")
OPUS = "claude-opus-5-6"


class CheckModelTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = temp.name
        self.hook = os.path.join(self.root, ".claude", "hooks", "check_model.py")
        os.makedirs(os.path.dirname(self.hook))
        shutil.copyfile(HOOK, self.hook)
        self.define(f"model: {OPUS}")

    def write(self, path, text):
        path = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(text)

    def define(self, line):
        self.write(".claude/agents/speckit-plan-agent.md",
                   f"---\nname: speckit-plan-agent\n{line}\n---\n\nmodel: not-this-one\n")

    def transcript(self, *models, started=None):
        folder = "projects/other-folder/s1/subagents"
        lines = [{"type": "user", "message": {"content": "hi"}}]
        lines += [{"type": "assistant", "message": {"model": model}} for model in models]
        self.write(f"{folder}/agent-a1.jsonl", "".join(json.dumps(x) + "\n" for x in lines))
        if started:
            self.write(f"{folder}/agent-a1.meta.json", json.dumps({"model": started}))

    def run_hook(self, stdin=None, **changes):
        data = {"session_id": "s1", "agent_id": "a1", "agent_type": "speckit-plan-agent",
                "transcript_path": os.path.join(self.root, "projects/folder/s1.jsonl")}
        data.update(changes)
        return subprocess.run([sys.executable, self.hook], input=stdin or json.dumps(data),
                              capture_output=True, text=True, check=False)

    def allowed(self, **changes):
        result = self.run_hook(**changes)
        self.assertEqual(result.returncode, 0, result.stderr)

    def blocked(self, text, **changes):
        result = self.run_hook(**changes)
        self.assertEqual(result.returncode, 2)
        self.assertIn(text, result.stderr)

    def test_right_model(self):
        self.transcript(OPUS)
        self.allowed()

    def test_wrong_model(self):
        self.transcript("claude-sonnet-5-6", started=OPUS)
        self.blocked(f"must run on {OPUS}, but runs on claude-sonnet-5-6")

    def test_similar_model_is_wrong(self):
        self.define("model: claude-opus-5")
        self.transcript(OPUS)
        self.blocked("must run on claude-opus-5,")

    def test_first_real_response_counts(self):
        self.transcript("<synthetic>", OPUS, "claude-sonnet-5-6")
        self.allowed()

    def test_model_it_was_started_with_before_any_response(self):
        self.transcript(started=OPUS)
        self.allowed()
        self.transcript(started="claude-haiku-5-5")
        self.blocked("runs on claude-haiku-5-5")

    def test_unknown_model_is_blocked(self):
        self.blocked("an unknown model")

    def test_aliases_and_suffixes(self):
        self.transcript(OPUS + "-20261201")
        for name in (OPUS, "opus", f'"{OPUS}[1m]"', "inherit"):
            self.define(f"model: {name}")
            self.allowed()
        self.define("model: sonnet")
        self.blocked("must run on sonnet")

    def test_others_pass(self):
        self.allowed(agent_type="Explore")
        self.allowed(agent_type="speckit-coordinator")
        self.allowed(agent_id=None)

    def test_fails_closed(self):
        self.blocked("the check itself failed", stdin="not json")
        self.blocked("the check itself failed", agent_type="speckit-missing-agent")


if __name__ == "__main__":
    unittest.main()
