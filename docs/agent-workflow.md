# Agent Workflow Guide

This project now has a beginner-friendly agent setup in:

- [.agents/team/planner.md](/Users/uacybersecurityofficer/Desktop/UA%20Projects/production_inventory_system/.agents/team/planner.md)
- [.agents/team/jarvis.md](/Users/uacybersecurityofficer/Desktop/UA%20Projects/production_inventory_system/.agents/team/jarvis.md)
- [.agents/team/friday.md](/Users/uacybersecurityofficer/Desktop/UA%20Projects/production_inventory_system/.agents/team/friday.md)
- [.agents/team/orchestrator.md](/Users/uacybersecurityofficer/Desktop/UA%20Projects/production_inventory_system/.agents/team/orchestrator.md)

## What each one does

`Planner`
- Designs the safest implementation approach first

`Jarvis`
- Writes and updates code

`Friday`
- Reviews and tests Jarvis's work

`Orchestrator`
- Tells the workflow to run Planner first, then Jarvis, then Friday automatically

## Important beginner note

The "automatic" part does not mean the files themselves run by magic in the background.

It means you use the orchestrator instructions so the assistant follows this sequence:

1. Planner plans
2. Jarvis implements
3. Friday reviews
4. If Friday finds issues, Jarvis fixes them

## Example prompt

You can use a prompt like this in chat:

```text
Use the workflow in .agents/team/orchestrator.md.

Task:
Fix the production order stage update flow.

Have Planner define the safest implementation approach first.
Then use Jarvis for implementation and Friday for review.
Do not mark the task complete until Friday has checked it.
```

## Simpler prompt

If you want something shorter, use:

```text
Use .agents/team/orchestrator.md for this task.
```

## When to use each file directly

Use `planner.md` when:
- you want architecture or sync planning before coding

Use `jarvis.md` when:
- you only want implementation help

Use `friday.md` when:
- code is already written and you only want review/testing

Use `orchestrator.md` when:
- you want Planner to guide the approach, Jarvis to build it, and Friday to check it automatically after
