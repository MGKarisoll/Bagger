"""Tests for usage.py. Run: python3 .claude/hooks/test_usage.py"""

import json
import os
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import usage  # noqa: E402  pylint: disable=wrong-import-position

MILLION = 1_000_000


def cost(model, **fields):
    total = usage.Total()
    total.add_request(model, fields)
    return total.cost_text()


class PriceTest(unittest.TestCase):
    def test_each_kind_of_token(self):
        opus = "claude-opus-5-5"
        self.assertEqual(cost(opus, input_tokens=MILLION), "$4.00")
        self.assertEqual(cost(opus, output_tokens=MILLION), "$20.00")
        self.assertEqual(cost(opus, cache_read_input_tokens=MILLION), "$0.20")
        self.assertEqual(cost(opus, cache_creation_input_tokens=MILLION), "$5.00")
        self.assertEqual(
            cost(opus, cache_creation_input_tokens=MILLION,
                 cache_creation={"ephemeral_1h_input_tokens": MILLION}), "$8.00")

    def test_modifiers(self):
        self.assertEqual(cost("claude-opus-5-5", output_tokens=MILLION, speed="fast"), "$40.00")
        self.assertEqual(
            cost("claude-opus-5-5", output_tokens=MILLION, inference_geo="us"), "$22.00")
        self.assertEqual(
            cost("claude-opus-5-5", server_tool_use={"web_search_requests": 3}), "$0.03")

    def test_haiku_long_prompt(self):
        haiku = "claude-haiku-5-5"
        self.assertEqual(cost(haiku, input_tokens=100_000, output_tokens=MILLION), "$0.51")
        self.assertEqual(cost(haiku, input_tokens=200_000, output_tokens=MILLION), "$2.60")

    def test_unknown_model_is_not_free(self):
        self.assertEqual(cost("claude-new-9", input_tokens=5), "unknown")

    def test_dated_model_id(self):
        self.assertEqual(cost("claude-haiku-4-5-20251001", input_tokens=MILLION), "$1.00")


class ReportTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.config = temp.name

    def write(self, path, lines, mtime=None):
        path = os.path.join(self.config, "projects", "p", path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write("\n".join(lines))
        if mtime:
            os.utime(path, (mtime, mtime))

    def reply(self, message_id, model, output):
        return json.dumps({"type": "assistant", "message": {
            "id": message_id, "model": model, "usage": {"output_tokens": output}}})

    def agent(self, name, agent_type, lines, mtime):
        self.write(f"s/subagents/{name}.jsonl", lines, mtime)
        self.write(f"s/subagents/{name}.meta.json", [json.dumps({"agentType": agent_type})])

    def run_usage(self, *args):
        return subprocess.run(
            [sys.executable, usage.__file__, "--session", "s", *args],
            env={**os.environ, "CLAUDE_CONFIG_DIR": self.config},
            capture_output=True, text=True, check=False)

    def test_table(self):
        opus = self.reply("m1", "claude-opus-5-5", MILLION)
        self.write("s.jsonl", [self.reply("m0", "claude-sonnet-5-6", MILLION),
                               self.reply("mx", "<synthetic>", 0), '{"type": "assi'])
        self.agent("a", "speckit-plan-agent", [opus, opus], 9)  # one response, two blocks
        self.agent("b", "speckit-implement-agent",
                   [self.reply("m2", "claude-sonnet-5-6", 1000)], 2)
        self.agent("c", "speckit-implement-agent",
                   [self.reply("m3", "claude-sonnet-5-6", 1000)], 3)
        lines = self.run_usage().stdout.splitlines()[2:]
        self.assertEqual(lines, [
            "| plan | claude-opus-5-5 | 1 | 0 | 0 | 0 | 1.00M | $20.00 |",
            "| implement | claude-sonnet-5-6 | 2 | 0 | 0 | 0 | 2.0k | $0.02 |",
            "| coordinator | claude-sonnet-5-6 |  | 0 | 0 | 0 | 1.00M | $10.00 |",
            "| **Total** | | | 0 | 0 | 0 | 2.00M | **$30.02** |",
        ])

    def test_last(self):
        self.agent("a", "speckit-plan-agent", [self.reply("m1", "claude-opus-5-5", 500)], 2)
        self.agent("b", "Explore", [self.reply("m2", "claude-haiku-5-5", 500)], 1)
        self.assertTrue(
            self.run_usage("--last").stdout.startswith("plan | claude-opus-5-5 | 500 tokens"))

    def test_nothing_found(self):
        result = self.run_usage()
        self.assertEqual(result.returncode, 1)
        self.assertIn("No transcript", result.stderr)


if __name__ == "__main__":
    unittest.main()
