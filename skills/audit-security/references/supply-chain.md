# Supply chain and release

License: MIT. Adapted from cloudflare/security-audit-skill (`SUPPLY-CHAIN-AND-RELEASE.md`, MIT), affaan-m/ECC (`mcp-dependency-review`, MIT), BagelHole/DevOps-Security-Agent-Skills (`supply-chain-attack-response`, MIT) and github/awesome-copilot (`agent-supply-chain`, MIT); see `../SOURCES.md`.

Use when the target resolves dependencies, builds from outside contributions, runs CI, creates, signs or promotes release artefacts, loads plugins, or updates installed software. This file covers the handoffs from source and dependency to the artefact a user runs. CI workflow files have their own file, `ci-workflows.md`.

## Discipline

- A mutable or known-vulnerable dependency is not a finding by itself. Show who can influence resolution, which build consumes it, and what execution or release boundary follows. Without that path it is a hardening note.
- Follow integrity across every handoff: source identity, resolved inputs, build worker, artefact identity, test result, signature or attestation, promotion, update consumer.
- A checksum fetched from the same place as the artefact proves nothing independent. Name the trusted root and what happens when verification fails.
- Registry, branch protection, hosted runner and signing-service settings are usually not in the repository. If one decides whether a lead happens at all, it is `needs validation`; if it only decides who can reach a bug you reproduced or fully traced, the bug stays confirmed with a conditional severity line per answer.
- A dependency you could not look at is not a clean dependency. Write "not checked" and why next to it, so that "no findings" in the report speaks only for what you actually read.

## Classes

Dependency and build inputs:

| Class | What to check |
|---|---|
| Source and namespace confusion | Resolver settings that can pick an unintended public or private namespace, a fallback registry or mirror; package names that exist in both; first install versus update behaviour |
| Mutable and unbound inputs | Branches, tags, unverified submodules, downloaded tools, remote includes, floating actions, container tags whose content can change without review. Require a lower-trust writer and a path into trusted output |
| Generated source and codegen | Generated clients, vendored archives, localisation, binary blobs shipped without the same review and integrity gate as source; who controls the generator's input |
| Build-context inclusion | Secrets, local config, `.git` metadata or test fixtures that end up inside a package or image because ignore rules are too loose |

Release and update:

| Class | What to check |
|---|---|
| Build-to-promotion substitution | Tests, review, signing and publishing referring to mutable tags, file names or channels rather than one immutable digest; every copy, repack and architecture merge |
| Release authorization and signing policy | Signatures accepted from the wrong workflow, repository, branch, environment or key role; consumers that check "a valid signature" but not the identity inside it; expiry and revocation that fail open |
| Update metadata and rollback | Updaters that authenticate payload bytes but not version, product, platform, channel, target path, expiry or rollback state; metadata and payload from different transactions; non-atomic install |
| Plugin and extension trust | Extensions gaining host authority beyond their declared scope; one publisher replacing another's identity; install hooks that run before authenticity and capability checks. A user installing their own plugin is not a privilege boundary |

Moves: walk backwards from a released digest or installed update to every source, generated input, credential, worker, cache, test result and authorization decision. Compare untrusted and protected workflow events side by side. Review revoked keys, failed downloads, missing attestations, partial platform releases, rollback and registry outages: the failure policy is part of integrity.

Validation: name the lower-trust actor, the source, cache, artefact or metadata it controls, the trusted job or updater that consumes it, and the result (unauthorized publication, code inclusion, secret disclosure, privileged execution). Prove artefact identity breaks across the handoff. Check package-manager, registry and signing defaults for the pinned versions. Test only with a harmless fixture repository, a dummy credential marker and a non-production namespace; never publish or touch a real release.

## Reviewing dependency changes in a diff

For each added or upgraded dependency:

1. Is it needed? Could the standard library or an existing dependency do it?
2. Is the version exact and in the lockfile? Did the lockfile change in ways the manifest change does not explain (new transitive packages, changed resolved URLs or integrity hashes)?
3. Does the package, or anything it pulls in, run install scripts? Read them at the exact version without installing. If the package is not already on the machine, getting it is a network fetch: ask the person first (the audit fetches nothing on its own). For npm use a registry spec with an exact version and scripts off, `npm pack pkg@1.2.3 --ignore-scripts`, then read `package.json` scripts and entry files; a git or tarball spec would run the package's `prepare` script. For Python, download the source distribution file itself (the `.tar.gz` listed on the package index page) and read `setup.py`, `pyproject.toml` and build hooks; never get it through `pip download` or `pip install`, which can build it and run `setup.py`.
4. Who publishes it, how many people can publish, how old is this release, and does the repository link match the package? A release published hours ago, a new maintainer, or a name one typo away from a popular package all deserve a stop.
5. Does the native audit report a known advisory for this version, and is the vulnerable code reachable? (Triage tree: `secure-code`, `references/hardening-patterns.md`, section 14.)

Signs of a malicious package, found by reading, never by running: install scripts that fetch or execute; reads of environment variables, `~/.npmrc`, `~/.ssh`, cloud credential files or browser profiles; outbound requests to hosts unrelated to the package's purpose; `eval` of decoded strings; obfuscated or minified code in a package that is not a build output; code that republishes other packages. If you must observe behaviour, do it only in a disposable sandbox with no credentials and logged egress, and only with the person's agreement.

## Dependency source redirection

Search manifests and config for settings that change where code comes from:

- Python: `--index-url`, `--extra-index-url` (the extra index is searched too, which enables dependency confusion), `pip.conf`, `[[tool.uv.index]]`, direct URL and VCS requirements.
- JavaScript: `registry=` and scoped registries in `.npmrc`, `resolutions`, `overrides`, `git+` and tarball URLs in `package.json`.
- Go: `GOPROXY` (including `direct` and `off`), `GONOPROXY`, `GOPRIVATE`, `GOSUMDB` (including `off`), `GONOSUMDB`, `GOINSECURE`, and `replace` directives in `go.mod`. Verify the list against `go help environment` for the Go version in use.
- Containers: base images by tag rather than digest; registries other than the expected one.
- Anything: `curl ... | sh` style installers in scripts, Dockerfiles and docs.

A redirection is fine when it points to the project's own reviewed registry; it is a finding when a lower-trust party can control what it resolves to.

## MCP server configurations

MCP configs start a process or connect to a remote server with the agent's tools and often with secrets. Review them as text; never run a configured command or start a server to confirm a finding.

Locate repository-scoped configs first (`.mcp.json`, `.github/mcp.json`, `.cursor/mcp.json`, `.vscode/mcp.json` and equivalents). Do not read home-directory or machine-wide configs unless the person asks.

For each server record: the command and arguments, the package or image it selects, any remote URL, which environment variables and headers it receives (names only), and what tools it would give the agent.

Classify the selected package or image:

| Selector | Result | Why |
|---|---|---|
| `package@1.2.3`, Python `package==1.2.3`, image `@sha256:<digest>` | Exact | The direct selector is fixed. This does not prove the transitive tree, provenance or safety |
| bare `package`, `@scope/package`, `package@latest` or any other dist-tag (`next`, `beta`), Python package without a version, image tag without digest (including version-looking tags) | High | A later run can execute different code without any change to the config |
| `^1.2.0`, `~1.2.0`, `>=1.2,<2`, `~=1.2`, `==1.*`, other ranges | Medium | Resolution can move within the range |
| local path, shell wrapper, editable install, direct URL, VCS reference, unknown binary, ambiguous syntax | Review | Version rules do not describe it; read it separately and never guess |

Parsing notes: for `npx --package X cmd` the package is `X`, not `cmd`; for `uvx --from X cmd` and `pipx run --spec X cmd` the package is `X`; for `docker run [options] image cmd` the image is the first non-option argument after options and their values. `-y` or `--yes` only suppresses a prompt; note it as context, not as a finding.

Also check:

- Secrets written into `args`, `env` or headers as literal values (report name and location only).
- Shell metacharacters or `sh -c` / `bash -c` in arguments.
- Remote server URLs: who operates the host, whether it is the project's own, what repository context it would receive.
- Tool-description text the server ships, if available as files: read it raw for hidden instructions (see `review-a-skill`).

Fix: pin the exact version the team has reviewed. Do not invent a pin by taking today's latest version; if the reviewed version is unknown, say so. End the report with its limits: no server was executed; a mutable reference is a review signal, not proof of compromise; an exact pin does not prove the whole tree; this is not a complete MCP security assessment.

## Vendored agent skills and plugins

When a repository vendors skills, plugins or MCP tool definitions as files, record a hash manifest after review: SHA-256 of every file, sorted by path, excluding build output and caches, plus one hash over the whole list. In CI, recompute and compare; any modified, missing or new file fails the check until it is reviewed again. This catches edits made after review and drift between the reviewed and the deployed copy. The review itself is `review-a-skill`.

## Responding to a compromised dependency

When an advisory or a maintainer says a version you might consume is malicious, work in this order. The audit reads and recommends; every command below only reads, and none runs the suspect package. Changing manifests, stopping deployments and rotating secrets are the person's actions: write them as recommendations and act on them only when the person tells you to.

1. **Contain.** Recommend pinning the last known good version exactly in every affected manifest and lockfile, and holding deployments of builds made since the bad version was published. List the files and pipelines concerned.
2. **Measure exposure.** Find where and when the bad version entered: `npm ls <pkg>`, the lockfile entries, `git log -p -- <lockfile>` for the time window, CI logs for builds that resolved it, developer machines that installed it. List every repository in the organisation that depends on it.
3. **Look for indicators.** Search the installed copy, CI caches and build outputs for the advisory's indicators (hosts, file names, strings) and for unexpected install scripts. Read, do not execute.
4. **Treat secrets as exposed.** Any secret available to a machine or CI job that installed the bad version during the window must be rotated. That includes CI tokens, cloud keys, registry tokens, SSH keys on developer machines. Rotation is the person's action; list what needs it.
5. **Notify.** Write a short incident note: package, affected versions, affected systems, status, actions taken, what others must do (do not deploy builds from the window, review logs for that window, rotate listed secrets).
6. **Replace or fork** if the maintainer account itself was compromised: recommend depending on a reviewed copy of the last good version from a source the person controls, pinned by commit.
7. **Prevent the next one:** lockfile-only installs in CI, install scripts blocked by default, actions and images pinned by SHA or digest, a waiting period before adopting brand-new releases, dependency review on every pull request.

## Release provenance

When the project publishes binaries or images, check that consumers can verify them against an identity, not only a signature:

- Signatures and attestations name the exact repository, workflow and ref that built the artefact, and the verifying side pins those values. A verification that accepts any identity (for example a certificate-identity pattern of `.*`) proves nothing.
- The checksum file is signed or published through a separate trusted channel.
- Release workflows run only from protected refs and environments; who can approve a release is written down.
- The updater, if any, checks version, channel and rollback, not only bytes.
