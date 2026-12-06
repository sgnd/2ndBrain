## What and why

<!-- What changes, and the reason. Link the issue if there is one. -->

## How it was checked

- [ ] `sh skills/check-headers.sh` passes
- [ ] `sh scripts/update-catalog.sh --check` passes
- [ ] A line in the "Unreleased" part of `CHANGELOG.md`

## For a skill that is new or changed

- [ ] Follows `skills/SPEC.md`, section 1: text only, nothing fetched or installed on the skill's word, the person decides
- [ ] Outside text was read at a pinned commit with `review-a-skill`; its licence allows what was taken
- [ ] The skill's `SOURCES.md`, `skills/SOURCES.md`, `skills/upstream.json` and `skills/LICENSES/` are updated
- [ ] A new skill has its row in `skills/README.md` ("The skills") and in `skills/SPEC.md`, section 3
