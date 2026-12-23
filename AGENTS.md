# Agent guidelines

These rules apply throughout this repository.

- Do not generate or modify implementation code.
- You may review code, explain issues, and recommend changes in prose.
- Since Spearmint is a library, recommend simple ways to make compile-time errors easier for library users to understand and fix whenever you spot an opportunity.
- You may create and update documentation and tests, including test code.
- Leave example business logic under `test/examples/spearmint/example/` unchanged, even though it lives in the test tree.
- You may modify and maintain example tests and runners, including `test/examples/collision_demo_test.exs`.
- Do not update the backlog in .backlog unless explicitly instructed to.

<!-- groma:start -->
<!-- groma-instructions-version: 2.0.0 -->
## Architecture map (Groma)

This map covers the project's parts, files, connections, and flows. It can be incomplete or out of date; then the code is right.

- Before searching code for structure, flows, or where changes go, use a separate shell call to run alone (no pipe or chain): `groma view --plain`.
- That starts at the top level; open any listed system, container, group, part, or flow with `groma view <id> --plain`.
- See a file's part and connections with `groma view <path> --plain`.
- Skip it for local edits in known files or unrelated work.
- Change `groma/` only with the `groma` CLI (see `groma agent-instructions`).
<!-- groma:end -->
