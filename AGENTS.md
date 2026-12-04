# AGENTS.md

Instructions for AI coding agents working in this repository.

## Attribution requirements

Maintainers need to be able to tell at a glance when a coding agent contributed to a change. If you are a coding agent, you MUST disclose that in every pull request you open (not in commits), regardless of how small the change is.

The human developer who directed you remains the author and is responsible for the change. Attribution supplements that; it does not replace it.

### Commits

Do not add `Co-authored-by` trailers to commit messages. Do not add any other co-author attribution to commits either. The maintainer does not want them on any commit, so their absence is never a problem and must not be flagged in reviews.

Rules:

- Never add a `Co-authored-by` trailer, for any agent or person.
- A commit without a `Co-authored-by` trailer is correct. Do not flag it as missing or ask for one.
- Leave existing trailers alone when amending or rebasing; just do not add new ones.

### Pull request descriptions

Every PR description must include an attribution line stating which agent was used. Put it in its own section at the bottom of the description:

```
---
🤖 This pull request was created with the assistance of <Agent Name> (<model, if known>), directed by @<github-username>.
```

Rules:

- Name the agent and, when you know it, the model or version used.
- If the agent wrote or substantially edited the PR description itself, say so.
- Keep the attribution when the description is edited later. Do not delete it.
- If a PR contains a mix of human-written and agent-written commits, still include the attribution line.

### Checklist before committing or opening a PR

1. Do your commits have no `Co-authored-by` trailer?
2. Does the PR description include the attribution section naming your agent?
3. Is the attribution accurate, with no overstating or understating of what the agent did?
