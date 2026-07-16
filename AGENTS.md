# terminator

## Cursor Cloud specific instructions

State of the repository (branch `main`): this repo currently contains **only**
`README.md` and this `AGENTS.md`. There is **no application code, no dependency
manifest (no `package.json`, `requirements.txt`, `pyproject.toml`, etc.), no
test suite, no lint config, and no build system** yet. As a result there is
nothing to install, build, lint, test, or run — the update script is
intentionally a near no-op that only installs dependencies if/when a manifest
appears.

Environment toolchain already present on the VM (no install needed):
`git`, `node` v22, `python3` 3.12, `make`. The Databricks CLI is **not**
installed.

Project direction (context only — not on `main`): the open work for this repo
is a Databricks data-analysis task (measuring how fast the "Terminator" closes
chats, chats-per-round via a `CID`). That work lives on a separate PR branch and
consists of docs, a `databricks` CLI helper script, and a SQL query template —
it needs an authenticated Databricks profile (`DATABRICKS_HOST` /
`DATABRICKS_TOKEN` secrets, or `databricks auth login`) rather than any local
build. There is no long-running service to start for this repo.
