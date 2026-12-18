# Security policy

A skill is text an agent treats as instructions. A wrong line can make an agent delete data, send it out or run code nobody read. That is why we treat such a line as a security problem, not only as a documentation bug.

## Report a problem privately

Use GitHub's private vulnerability reporting: open the **Security** tab of this repository and choose **Report a vulnerability**. Only the maintainers see the report.

If that button is not there, open an issue that says you have a security report and asks for a private way to send it. Put no details in the issue.

Please include:

- the file and line, and the exact text;
- what an agent does when it follows that text, and in which agent or tool you saw it;
- what you expected instead.

There is no fixed response time. Reports are read before other issues.

## In scope

- A skill that tells an agent to do something harmful: delete or change data without the person's yes, send data out, read or print a secret, run or install code that was not shown, skip a check the person asked for, or hide what it does.
- Hidden content in a skill: invisible or look-alike characters, hidden markup, encoded text.
- A skill that tells the agent to fetch and follow instructions from the web.
- A script in this repository (`starter/tools/`, `skills/check-upstream.sh`, `skills/check-headers.sh`, `scripts/update-catalog.sh`) or the workflow in `.github/workflows/` doing more than its header says.

## Out of scope

- Bugs in an agent or a tool itself. Report those to its vendor.
- A problem that exists only in an upstream source and was not copied here. Report it to that project. If our text carries the same problem, report it here too.
- Wrong credit or licence details. Open a normal issue.

## Supported versions

The newest release and the `main` branch.
