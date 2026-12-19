# Changing a credential for someone

Read this when the person asks you to reset, set or rotate a password, token or key for an account (their own, a colleague's, a service's), on a host or in an application. A credential that leaked or may be known to someone else is an incident: read `references/incident-response.md` first.

The failure this answers, seen in a real session: the agent asked twice for the account name the person had given, used the application's "send reset email" when the person had asked for a value stored in their secret manager, asked for the name of a credential the agent itself had created, and gave the person commands to copy and run that the agent could have run itself.

## The method

1. **Take what the request already says.** The account, the system and the method (a value stored in the secret manager, a reset link, a temporary password) are in the person's message or in the notes. Write them down in your plan. Ask only for what is missing from both, once. Check that the account exists with a read-only command; do not ask.
2. **Use the method that was asked for.** A reset email or link, a recovery channel, or a temporary password sent to someone is used only when the person asked for that method by name. A reset email cannot be recalled: once sent, the person who asked has nothing to hand over. Do not name another method to the person either, not as a faster alternative and not as an undo: an undo of a credential change is another value made the same way.
3. **Create the value inside the secret manager.** Generate it so that it never appears in the transcript, the output or a file: the manager's own generate command, or one shell line that reads a random value into an environment variable and stores it from there. Name it by a pattern the person can find (`<system>-<account>-reset-<YYYY-MM-DD>`), refuse a name that exists, and say the name in the same message.
4. **Pass the value by reference.** The command that sets the value on the host or in the application takes the secret manager's reference (`credential:<name>`, a file path of mode 0600, an environment variable the tool fills), never the value on a command line, where `ps` and shell history keep it.
5. **Run the steps yourself where you can.** Run every step your tools allow. Hand the person a command only for a step that needs them: a tool-native approval, a value only they know, a sign-in. Then give that one command, once, say it is the only step that needs them, and say what it changes.
6. **Keep the tool's approval its own.** When the tool asks for a confirmation (an approval prompt, a dry run that stops, a `--yes` flag), that confirmation is the person's. Do not add the flag, answer the prompt or look for a path around it. Run the dry run yourself and show what it would change. When the tool has no approval of its own, the step that changes the credential is still the "person says yes" step of `SKILL.md` section 2: show the exact command once and wait for their yes. The request to reset is the yes to prepare (value, lookup, dry run), not to apply.
7. **A no ends the attempt.** When the person declines, or the tool reports the approval was refused, stop. Do not send the command again, rephrase it, or try another route to the same change. Report what stands and what was not changed.
8. **Verify without the value.** Check the result by an audit line, an exit code, a login test the tool does by reference, or the account's changed time. Never read the value back to check it. The person reads it themselves, in their own terminal, to hand it over.
9. **Record it.** Write the operation in its run log (or the notes): the answers given, the credential's name, the approval and whether it was used, each step with its proof. A fresh session then continues from the last checked step and does not ask again.

## When you are tempted to skip a step

| What you might think | Answer |
|---|---|
| "I will confirm the account name to be safe." | The name is in the request. A read-only lookup confirms it without asking. |
| "A reset email is the standard way." | The person chose a method. Another method needs their word. |
| "I will mention the reset email as a faster option, without running it." | Offering it reopens a choice the person made. Name only the method they asked for. |
| "It is faster if they run these five commands." | Run them yourself. Only the step that needs them is theirs. |
| "I will add `--yes`; they already said reset it." | The request is for the change. The tool's approval is a separate yes, for that command. |
| "They said no; maybe they did not understand." | Report what the command would do and stop. They ask again if they want it. |
| "I will print the password once so they can copy it." | They read it from the secret manager themselves. |

## Checks before saying "done"

- [ ] No question repeated what the request or the notes already said.
- [ ] The method used is the one the person named; no other recovery channel was used or offered.
- [ ] The value never appeared in the transcript, the output, a file or a command line.
- [ ] Every step the tools allowed was run by you; the person was given only steps that need them, once.
- [ ] No approval flag or prompt was answered for the person, and nothing was retried after a no.
- [ ] The result was verified without reading the value, and the run log names the credential and the proof.
