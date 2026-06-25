## Planner-Builder-Reviewer Workflow

Use this file when you want Planner, Jarvis, and Friday to work as a simple team.

### Roles

- `Planner` designs the implementation approach first
- `Jarvis` implements the requested change
- `Friday` reviews and verifies the result

### Default workflow

1. Read the user request and relevant project files
2. Ask Planner to create the implementation plan
3. Ask Jarvis to implement the change using the plan
4. After Jarvis finishes, automatically hand off the result to Friday
5. Ask Friday to review the diff, risks, and verification status
6. If Friday finds issues, hand the findings back to Jarvis for fixes
7. Repeat until Friday reports no blocking findings or the task is blocked

### Completion rule

Do not mark the task complete immediately after Jarvis finishes.

A task is only complete when:

- Planner has outlined the approach when planning is needed
- Jarvis has finished implementation
- Friday has completed review
- Any blocking findings have been resolved or clearly reported

### Prompt template

Use this workflow:

`Planner`:
- define the implementation plan
- identify risks, chunking strategy, and failure handling when relevant
- list assumptions

`Jarvis`:
- implement the request using Planner's plan
- summarize the change
- list assumptions

Then `Friday`:
- review Jarvis's work
- identify bugs, regressions, and missing checks
- report verification status

If Friday finds problems, return them to Jarvis and continue until clean or blocked.
