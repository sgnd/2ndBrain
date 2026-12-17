# Rules for tools

Read it when you run or change a script in `work/tools/`.

- One script, one job. The header says what it does, what it reads, what it changes and how it exits.
- A script that changes something has a dry run, never overwrites a file and never prints a secret.
- A script has a test that fails when the script is broken.
- Run a script from its folder in `work/tools/`. A link from your home folder is a convenience, not a second copy.
- Stop only the processes you started, by their process number. Never stop a program by its name: other sessions
  share the machine.
