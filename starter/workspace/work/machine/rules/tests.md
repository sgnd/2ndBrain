# Rules for tests

Read it when you write, change or review a test, or fix a bug.

- Write the test first, watch it fail for the right reason, then write the change. A bug fix starts with a test that
  reproduces the bug.
- Test behaviour that a user or caller can see. Do not pin the way the code is built inside.
- Use the real thing where you can (a temporary folder, a local fixture) and a stand-in only for what you cannot run.
- A test that cannot fail is removed. Prove a new test can fail by breaking the code once.
- A green run names the commands it covers. Say which ran here and which were left to CI.
