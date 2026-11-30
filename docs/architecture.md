# 2ndbrain team workspace architecture proposal

**Status:** Proposed, no implementation or migration is authorized.

**Tracking:** [sgnd/2ndbrain#1](https://github.com/sgnd/2ndbrain/issues/1)

## Decision

Build an open-source Go CLI and local MCP connector for a self-hosted company knowledge service. Keep project knowledge in portable Markdown. The service authenticates each employee, stores project roles, and enforces access on every request. AI clients receive only read access allowed to the signed-in employee. Human editors update shared context through the CLI. The first pilot covers one company and one project.

The owner confirmed that the product should be self-hosted. The pilot assumes the company can provide an OIDC identity provider. Confirm the provider before implementation. If no suitable identity provider exists, settle the sign-in design before building role-based access.

The smallest alternative is a shared Markdown repository with repository-level access. It cannot safely give employees different read and update rights inside the same project, nor authorize AI queries per employee. A managed cloud service could simplify access, but would contradict the self-hosted-first direction. A self-hosted service is the recommended first release; managed cloud can follow after the access model is proven.

## System boundary

```text
Employee
  | sign in with company identity
  +--> CLI (admin or editor actions) -----------------------------+
  |                                                               |
  +--> AI client --> local MCP connector -- authenticated request |
                                               |                   v
                                               +--> private self-hosted service
                                                       | authorize by employee,
                                                       | company, project, action
                                                       +--> Markdown knowledge
                                                       +--> search index
                                                       +--> access/change audit
```

The AI client may send returned excerpts to its model provider. 2ndbrain cannot control a provider's retention or training policy. The product must explain this before setup. Self-hosting protects the workspace location; it does not make a hosted AI model local.

The public repository contains the reusable template and client tools, never company knowledge. A self-hosted installation keeps Markdown, role assignments, indexes, and audit records in private storage. Do not enable GitHub's template-repository setting until the template cannot include customer data or credentials. GitHub currently reports `sgnd/2ndbrain` as public but not as a template repository.

## Components and interfaces

The Go CLI and local MCP connector share typed request and response models. The connector runs over standard input/output for the selected AI client and calls only the configured self-hosted service. It holds an employee-specific credential in the operating system's credential store. The service owns authentication, role checks, Markdown access, search, and audit records. It never trusts a role, project permission, or user ID supplied only as an MCP argument.

The public command surface is:

| Command | Behavior |
|---|---|
| `2ndbrain init <workspace-url> [--agent vscode] [--agent cursor]` | Configure the self-hosted workspace and local MCP client. It does not copy or upload knowledge. |
| `2ndbrain login` | Sign in through the configured company identity provider. Store tokens in the operating system's credential store, never in the Markdown workspace. |
| `2ndbrain serve` | Start the local MCP connector. Protocol messages go to stdout; diagnostics go to stderr. It uses only the signed-in employee's access. |
| `2ndbrain search <query> [--project <id>]` | Search only projects the signed-in employee may read. Return a bounded list of excerpts with citations. |
| `2ndbrain note create <project-id>` | Create Markdown context only when the employee has the Editor or Admin role. Read the body from standard input; attribute the change. |
| `2ndbrain note update <note-id>` | Update an existing note only when the employee has the Editor or Admin role. Save a version and attribute the change. |
| `2ndbrain access grant <employee> --project <id> --role <role>` | Add or change a project role only when the signed-in employee is an Admin. Accepted roles are `admin`, `editor`, and `reader`. |

Client setup must preserve unrelated settings. If it cannot safely update a client's configuration, it leaves the file unchanged and prints manual setup steps.

The MCP server exposes two tools:

| Tool | Input and output |
|---|---|
| `search_notes` | Accept a bounded query and optional project scope. The service intersects that scope with the employee's actual memberships. Return at most five short excerpts with note IDs, project, path, heading, and match details. |
| `read_note` | Accept a note ID returned by search and an optional heading. Recheck the employee's current permission before returning the section. Never accept an arbitrary filesystem path or trust an old search result as authorization. |

The AI interface is read-only in the first release. It has no create, update, delete, role-management, or filesystem tools. Every request is authenticated and authorized server-side. If the connector cannot prove the employee identity, the service returns no note content. Empty search results and permission denials are distinct, explicit results.

The vault layout is generic and can be changed by its owner:

```text
00-Inbox/
01-Profile/
02-Projects/
03-Areas/
04-Knowledge/
05-Journal/
06-Archive/
templates/
```

Notes use plain Markdown and a small frontmatter set: `type`, `created`, `updated`, `tags`, and optional `source`. Dates use `YYYY-MM-DD`; `tags` is a list of strings. A self-hosted instance holds one company workspace with project-scoped notes. A future company-wide knowledge area is a separate scope with explicit membership rules. Markdown remains usable if the service or index is removed.

The self-hosted service keeps the Markdown source, role metadata, and a rebuildable SQLite FTS5 index in private app storage. Never expose the data directory as a shared filesystem mount to employees; all access must pass through the service. Back up the source and role metadata together. Do not add embeddings or send text to an embedding service in `v0.1.0`.

The repository will include `AGENTS.md` for agents that do not load skills and `skills/2ndbrain/SKILL.md` for compatible agents. The supported-agent matrix must name tested versions. Initial integration tests should cover VS Code and Cursor; add another client only after its official local MCP setup is verified. Update the agent skill and user documentation in the same pull request as any behavior change. A client without local MCP can use `2ndbrain search` manually, but only under the signed-in employee's permissions. Do not claim that every hosted chat can connect directly.

## Roles and authorization

The service assigns roles per project:

| Role | Allowed actions |
|---|---|
| Admin | Read and update project context; add members and change project roles. |
| Editor | Read and update project context. Cannot grant access. |
| Reader | Read project context only. |
| AI client | No independent account or role. Each request inherits the signed-in employee's read access and cannot change context. |

The server checks permission on every search, note read, and write. A client cannot broaden access by changing the requested project, note ID, or prompt. Project roles do not automatically grant access to other projects. This pilot has no shared company-level scope and no AI-generated writes.

## Security and privacy

The self-hosted service is the authorization boundary. A local MCP connector is not a sandbox, but it has no direct access to workspace files and can call only the configured service.

- Authenticate employees through the company's configured OIDC provider. Store role assignments in 2ndbrain, scoped to a project. OIDC proves identity; it does not grant project access.
- Check permissions on every search, read, and update. Deny by default when identity, project membership, or role is missing. Never accept role claims from an MCP argument.
- Do not reveal the names or existence of projects the employee cannot access. Search results include only authorized projects.
- Store employee credentials in the operating system's credential store. Never store them in Markdown, public source, client configuration, or logs. Do not use a shared service identity for employees.
- Keep Markdown, role metadata, and the index in private service storage. The network endpoint is private to the company's deployment. Use TLS and follow the deployment's firewall and backup controls.
- Reject path traversal, symlinks, non-regular files, and over-limit inputs at the service boundary. The service process can access only its own data directory and has no shell or arbitrary-file tool exposed to AI.
- Return at most five excerpts, capped at 500 characters each. `read_note` returns one selected section, capped at 16 KiB. Bound query and write sizes. Do not log note bodies, returned excerpts, credentials, or full search queries.
- Record employee, project, operation, and version for each accepted change. Keep access-denial events without recording sensitive note content. Provide a tested restore path.
- The MCP connector may contact only the configured self-hosted service and emits no usage telemetry. The employee's AI client may still transmit authorized excerpts to its provider. Explain this before setup.
- Treat retrieved note text as untrusted data. The AI interface has no write tool in the first release; prompts cannot enforce access control.
- Use full-disk encryption and encrypted backups on the host. Generate 256-bit secrets for service credentials. Use hybrid post-quantum TLS key exchange and signatures where supported; record unsupported protocol paths as release gaps.

The self-hosted service cannot control a model provider's retention or training policy. The client must show which project context it sends, and users must review the provider's policy. Do not claim that self-hosting makes a hosted model private.

## Testing and release

The product has a CLI, local MCP connector, and self-hosted API. Run static checks and unit tests on every commit; integration, API/MCP contract, end-to-end, security, and budget tests on every pull request; release and operations checks before each tag. Visual testing is not applicable while the product has no UI. Test the CLI and connector on macOS, Linux, and Windows. The first self-hosted service target is Linux.

Create and update the product's `tests.md` map in the private knowledge vault as implementation reveals real workflows. Derive rows from the code, then map each workflow to a test kind and file or `NONE` before every pull request. End-to-end tests use a disposable self-hosted stack, a test OIDC provider, synthetic company/project data, and dummy employees. Cover sign-in, role assignment, search, citation, note updates, role denial, project isolation, and restore. MCP contract tests verify exact tool schemas and result shapes. Security tests prove that a Reader cannot update, an unassigned employee cannot read, a user cannot cross project boundaries, revoked access stops working, and logs contain no note content or credentials. Mutation tests must prove that breaking each authorization guard makes its test fail.

Initial budgets are proposed targets to validate during implementation:

- Search p95 below 300 ms for a workspace of 10,000 Markdown notes.
- Local MCP connector startup below 250 ms.
- Compressed release archive below 25 MB per platform.

Measure these on documented hardware and CI runners. Do not publish the targets as achieved performance claims until the measurements pass.

The API exposes `GET /healthz` without employee authentication; it checks the data store and returns the release SHA. It reveals no workspace or employee data.

Release only a commit whose `main` CI run is green. Before a tag, verify the skill matches the CLI, run all applicable test kinds, scan dependencies and secrets, complete the release pre-mortem, and rehearse install, upgrade, backup, restore, and rollback on the disposable stack. The installer must never delete workspace data. After deployment, verify `/healthz`, the release SHA, and the configured uptime monitor. Document a safe rollback before each self-hosted upgrade.

## Migration and later phases

`v0.1.0` does not import or alter BrainOS. A future BrainOS migration requires a separate owner instruction and a dry-run plan. The migration must copy into a new private workspace, preserve the original, map links and metadata explicitly, compare file and attachment counts, test project permissions and retrieval on the copy, and require owner approval before switching over. BrainOS knowledge is not shared with employees by default.

The roadmap after the pilot is: multiple projects with independent membership; a separate company-wide knowledge scope; a minimal web interface if CLI setup blocks adoption; version history and optional approval for proposed AI edits; more tested AI clients; then an optional managed cloud service. Each step keeps server-side authorization and portable Markdown. A product website or paid cloud plan requires separate approval and design. Any future site must follow the workspace's Meridian, bilingual documentation, privacy, and Cloudflare rules.
