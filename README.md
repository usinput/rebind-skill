# Rebind skill

An [Agent Skill](https://agentskills.io) that lets a coding agent use
[Rebind](https://rebind.gg) through the `rebind` command: do a task on
screen, read a recording, and write Rebind scripts and packages.

## Install

```sh
npx skills add usinput/rebind-skill
```

It needs Rebind 3.24.1 or later running, with `rebind` on your `PATH`.

## Files

- `SKILL.md`: the rules the agent follows.
- `references/runner.md`: how the runner carries out steps.
- `references/scripts.md`: writing scripts and packages.
- `references/recordings.md`: recording and reading recordings.
- `references/sdk.md`: every `rb` call and every `rebind` command, as of
  the release this copy was published with. `references/rebind.d.luau` is
  the same typedef, for an editor's Luau language server.
- `task.luau`: runs the job in `job.luau` in one `rebind run` (the agent
  passes the job with `--with job.luau='...'`), and keeps for 15 minutes
  which entries finished and which windows a failed run left open.
- `job.luau`: the job the agent writes.
- `drive.luau`: sends a task's steps and reports what happened.
- `remember.luau`: runs a task's steps through `drive`, lists each
  app's menu shortcuts and turns a menu item's name into its keys.
- `bench/`: tasks on real apps, each with a setup and a check.

## Check

The top of `bench/bench.luau` lists the commands that run one bench task.
They run on macOS only and send real keys and clicks.
