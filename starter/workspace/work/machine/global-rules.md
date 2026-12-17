# Global rules

The rules for every session, whatever folder it starts in. Link this file from each assistant's own global file, so
there is one copy.

- Scope: these rules cover this workspace and the repositories of its projects. Push, merge and deploy only when asked,
  as `AGENTS.md` says; anywhere else, ask before a push, a merge, a deploy or a deletion.
- Questions: a worker session sends its questions and approval requests to the session that started it, with a
  recommendation, and carries on with that recommendation where it can. Only the coordinator talks to the person.
- Hard limits: the list "Ask first" in `AGENTS.md` needs the person's yes for each action.
- Never wait idle: while something runs, do the next independent step.
- Never end a turn while the work asked for is unfinished.
- Keep one written list of planned work per project. A row is dropped only when the person says so.
