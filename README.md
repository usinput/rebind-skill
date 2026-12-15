# Rebind skill

An [Agent Skill](https://agentskills.io) that lets a coding agent use
[Rebind](https://rebind.gg) through the `rebind` command: do a task on
screen, read a recording, and write Rebind scripts and packages.

## Install

```sh
npx skills add usinput/rebind-skill
```

It needs Rebind 3.24.0 or later running, with `rebind` on your `PATH`.

## Files

- `SKILL.md`: the rules the agent follows.
- `references/runner.md`: how the runner carries out steps.
- `references/scripts.md`: writing scripts and packages.
- `references/recordings.md`: recording and reading recordings.
- The end of `SKILL.md`: every `rb` call and every `rebind` command, as of
  the release this copy was published with. `references/rebind.d.luau` is
  the same typedef, for an editor's Luau language server.
- `task.luau`: runs the job in `job.luau` in one `rebind run`.
- `job.luau`: the job the agent writes.
- `drive.luau`: sends a task's steps and reports what happened.
- `remember.luau`: runs a task's steps through `drive` and lists each
  app's menu shortcuts.
- `bench/`: tasks on real apps, each with a setup and a check.

## Check

The top of `bench/bench.luau` lists the commands that run one bench task.
They send real keys and clicks.
