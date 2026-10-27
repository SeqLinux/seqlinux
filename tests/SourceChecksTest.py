"""Syntax checks must reject invalid code without executing it."""
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location('source_checks', Path(__file__).resolve().parents[1] / 'tools/check_source.py')
CHECKS = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(CHECKS)


class SourceChecksTest(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix='seq-syntax-')
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)

    def file(self, name, contents):
        path = self.root / name
        path.write_text(contents)
        return path

    def test_python_is_compiled_not_imported(self):
        path = self.file('source.py', 'raise RuntimeError("must not execute")\n')
        self.assertEqual(CHECKS.check(path), 'Python')

    def test_extensionless_python_is_checked(self):
        path = self.file('helper', '#!/usr/bin/env python3\nif broken\n')
        with self.assertRaises(SyntaxError):
            CHECKS.check(path)

    def test_shell_is_parsed_not_executed(self):
        path = self.file('bashrc', 'exit 42\n')
        self.assertEqual(CHECKS.check(path), 'Shell')

    def test_extensionless_shell_and_pkgbuild_are_checked(self):
        for name, prefix in (('helper', '#!/bin/bash\n'), ('PKGBUILD.in', '')):
            with self.subTest(name=name), self.assertRaises(subprocess.CalledProcessError):
                CHECKS.check(self.file(name, prefix + 'if then\n'))

    def test_json_is_checked(self):
        self.assertEqual(CHECKS.check(self.file('data.json', '{}')), 'JSON')
        with self.assertRaises(json.JSONDecodeError):
            CHECKS.check(self.file('data.json', '{broken'))

    def test_qml_is_not_claimed_as_validated(self):
        self.assertIsNone(CHECKS.check(self.file('view.qml', 'not valid QML')))


if __name__ == '__main__':
    unittest.main()
