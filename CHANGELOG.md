# Changelog

What changed in this repository, newest first. No release has been tagged yet, so every change sits under "Unreleased", with the pull request that made it.

## Unreleased

### Added

- A README that says what the repository is, how to install the skills and how they are made, with a catalog generated from the skill headers by `scripts/update-catalog.sh`; `CONTRIBUTING.md`, `SECURITY.md`, issue and pull request templates, and a workflow that runs the header check and the catalog check.
- `skills/check-headers.sh`: fails when a `SKILL.md` header is not valid YAML with only `name` and `description`.
- Reviewed upstream text, round two: remove what a change replaces in the same change (test-code, write-docs, design-system-of-code); finding IDs and severity in design-interface; the store console in grow-product; the drift check handles shallow clones (write-docs). (#9)
- Reviewed upstream text for five skills: four test checks in test-code; the merge-base review diff in review-code; a dated handover and a full "green" in work-with-agents; reading production's real shape before working on it, in run-servers and ship-releases. (#8)
- Six parts of mattpocock/skills as text: vertical slices in test-code, handover and dated claims in work-with-agents, a prototype guide in plan-product, a docs-site guide in write-docs. (#7)
- Reference material for eight skills: Swift 6 migration (write-swift), wrong-and-right SQL (use-postgres), secure Go (write-go, secure-code), mutation testing (test-code), copy samples and international search (grow-product), four prioritization frameworks (plan-product), proof before done (fix-bugs). (#6)
- Three skills split out by job: write-a-skill, set-agent-permissions, get-reviewed. The library goes from 19 to 22 skills. (#4)
- The skill library: 19 skills by stage, their sources and licences, `skills/SPEC.md`, and `skills/check-upstream.sh`, a read-only check of which source moved since its pin. (#2)

### Changed

- Descriptions that hold `: ` are quoted, so GitHub and strict YAML readers accept every header.
- One rule for installs (a request that names a tool is the yes to add it, after the exact pinned command is shown) and one for asked-for actions (an explicit request to commit, push or publish is the yes for exactly that action), said the same way in every skill. (#5)

### Fixed

- The findings of the first test of the library, where a fresh agent used each skill on a small task: run-time lookups removed or turned into an ask, places that disagreed made to agree, missing guidance added. (#3)
- Leftovers of that test: grow-product asks before it opens a page or searches the web; the licence table and the source count in `skills/README.md`. (#4)
