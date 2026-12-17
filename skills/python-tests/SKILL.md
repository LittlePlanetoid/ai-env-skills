---
name: python-tests
description: Writes Python tests the user's way, using pytest with tests grouped in Test* classes, testing behaviour and edge cases with few tests, no mocks, and a tests/ folder that mirrors src/. Then runs the tests and fixes failures. Use when the user asks to write, add, fix or review Python tests, test a Python module or function, add pytest coverage, or mentions pytest, unit tests or test_*.py files.
argument-hint: "[module, function or change to test]"
---

# Python tests

Write tests for $ARGUMENTS, or for the code changed in this conversation if
no target is given.

## Steps

1. **Read the code.** Read the public functions and classes under test and
   their callers. List the behaviours they promise and the edge cases: empty
   input, bad input, boundaries, errors raised.
2. **Find the file.** For `src/<pkg>/<path>/<module>.py`, put the tests in
   `tests/<path>/test_<module>.py`. Add to that file if it exists. Put
   fixtures shared by several test files in `tests/conftest.py`, or in the
   `conftest.py` of the closest shared folder.
3. **Write the tests.** One `Test<Thing>` class per class or function under
   test, one `test_<behaviour>` method per behaviour. A file with a single
   test gets a plain `test_<behaviour>` function, no class. Use plain
   `assert`, `pytest.raises` for errors and `@pytest.mark.parametrize` for
   the same behaviour with several inputs.
4. **Note how to run each test.** Right above each test, write a comment
   with the command that runs only that test:

   ```python
   class TestParseName:
       # NOTE: uv run pytest tests/test_names.py::TestParseName::test_rejects_empty_name
       def test_rejects_empty_name(self):
           ...
   ```

   If the test has decorators, the comment goes above them.
5. **Run.** Run `uv run pytest -q` on the new file, then on the whole suite.
   On failure, rerun only the failing tests (`uv run pytest -q --lf`) rather
   than reading the whole suite's output.
6. **Fix.** If a test fails because the test is wrong, fix the test. If it
   fails because the code is wrong, keep the test, do not change the code,
   and tell the user about the bug.

## Rules

- pytest only, never `unittest.TestCase`. Classes are plain groups: no
  `__init__`, no `setUp`; use fixtures.
- No mocks: no `unittest.mock`, `MagicMock`, `patch`, `mocker` or
  `monkeypatch.setattr` on the code's own collaborators. Use the real objects,
  `tmp_path` for files, and real data. When a dependency cannot run in tests
  (network, paid API), write a small hand-written fake class with the same
  methods and pass it in; if the code cannot take it in, tell the user
  instead of patching.
- Few tests: one per behaviour or edge case. No tests for trivial code
  (getters, plain data classes, re-exports), and no tests that only repeat
  the implementation.
- Test what the code does through its public interface, never its private
  helpers or how it calls them, so a refactor does not break the tests.
- Name tests as the behaviour they check: `test_rejects_empty_name`, not
  `test_validate_2`.
