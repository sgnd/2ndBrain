Adapted from the markdown-mermaid-writing skill by Clayton Young / Superior Byte Works, LLC (https://github.com/SuperiorByteWorks-LLC/agent-project, Apache-2.0), as distributed in K-Dense-AI/scientific-agent-skills at commit 4c84072e38c3 (that repository is MIT, Copyright (c) 2025 K-Dense Inc.); changed by us.
License of this file: Apache-2.0. The changes are listed in `SOURCES.md`.

# Diagrams in Markdown (Mermaid)

Read this when a relationship, flow, schema, timeline or state machine would be clearer as a diagram than as a paragraph. A diagram written as Mermaid inside a Markdown file is plain text: it diffs cleanly in version control, an agent can read it without vision, and a host that supports Mermaid renders it without a separate build step.

Use a diagram for structure. Measured data, uncertainty, statistics and exact geometry need a plotting tool or an image made from the data, not Mermaid. Follow the requested output format and the repository's conventions first.

## 1. Choose the type that fits the question

Do not default to a flowchart. Match the shape of the information.

| You want to show | Diagram type |
|---|---|
| Steps and decisions | Flowchart |
| Calls between services, request and reply, messaging | Sequence diagram |
| A data model or schema | Entity-relationship diagram |
| States and the transitions between them, a lifecycle | State diagram |
| A project schedule or roadmap | Gantt |
| Events in order of time | Timeline |
| Class or type relationships | Class diagram |
| System architecture at several zoom levels | C4 |
| A hierarchy of ideas | Mindmap |
| Branching and merging strategy | Git graph |
| Two-axis comparison or prioritisation | Quadrant |
| Parts of a whole | Pie |
| Magnitude of flows between stages | Sankey |
| Work items by status | Kanban |

Mermaid supports more types, and syntax differs between versions (for example the radar chart is written `radar-beta` and the XY chart `xychart-beta` in some versions, and C4, Sankey and Kanban are newer or experimental types that older renderers may not draw). Look up the exact syntax for the type you use in the renderer's documentation, or copy a working example from the project.

## 2. Keep it small and readable

| Size | Strategy |
|---|---|
| Up to about 10 nodes | One flat diagram |
| 10 to 20 | Group related nodes into two to four subgraphs |
| 20 to 30 | Subgraphs are required; three to six, each with a clear title; consider an overview plus detail diagrams |
| Over 30 | Split into several diagrams: an overview of the groups, then one detail diagram per group, linked in the text |

- Labels are short: three to six words per node, one to four per edge. Complexity comes from structure, not long labels.
- Reduce crossing lines by grouping nodes that connect closely.
- Use a few named styles (`classDef`) for layers or kinds, at most three or four. Prefer the host theme to custom colours, so light and dark themes both work.
- Descriptive identifiers in `snake_case` for flowchart nodes make the source readable. Other diagram types have their own naming rules.
- In a README, keep a diagram to seven nodes or fewer (`readme.md`).
- Put the diagram next to the text it explains, not in a "Figures" section at the end.

## 3. Accessibility

Add a title and a description to each diagram, in types that support them:

```mermaid
flowchart LR
    accTitle: Request path through the proxy
    accDescr: A client request reaches the proxy, which forwards it to the application and returns the reply.
    client[Client] --> proxy[Proxy]
    proxy --> app[Application]
    app --> proxy
    proxy --> client
```

Use three to eight words for the title and one or two sentences for the description. Not every diagram type emits this metadata in every renderer. Where it does not, put a short italic sentence above the code block that says what the diagram shows, and give the key numbers in a table next to it.

Do not use colour as the only carrier of meaning. Do not put emoji on nodes: they render differently across systems and add noise.

## 4. Check the render where it will be read

- A host renders Mermaid only if it supports it, at its own version. Plain Markdown viewers may show the source as code. Newer diagram types may not render on an older host.
- Check the version the destination uses (some hosts publish a way to display it) before you use a newer type or option.
- A preview on your machine does not prove the destination will render the diagram.
- Where Mermaid is not supported, supply an exported image (SVG or PNG) with a text description beside it, and keep the source file with it.
- Keep the Markdown source, the exported image and the renderer version together, so the diagram can be regenerated. Name the renderer version in the commit or the document note.
- Initialisation directives in the diagram header (`%%{init: ...}%%`) are deprecated in favour of front-matter configuration in recent versions. Prefer the host theme and avoid configuration where you can.

Exporting needs a renderer such as the Mermaid command-line tool and a browser. Installing one: a request that names it is the yes to adding it. Show the exact command with the pinned version and what changes in the project files. If the person gave that exact command with a pinned version, or says yes to the one shown, run it and do not ask again. A command without a pinned version is shown again with the version pinned and waits for a yes. Check the version against the renderer's own documentation (ask the person which version they use).

## 5. Typical uses in technical documents

- **Decision record**: a flowchart of the structure before and after the decision (`decision-records.md`).
- **README**: one flowchart of how the pieces fit, seven nodes or fewer.
- **Runbook**: a flowchart of the decision path ("is the service listening? yes: check the firewall").
- **Pull request**: the smallest useful visual: a sequence diagram for changed call order, or a file tree for moved files.
- **Data model**: an entity-relationship diagram next to the schema, generated from it when possible so it cannot drift.
- **Lifecycle**: a state diagram for anything with statuses (orders, jobs, subscriptions).

## 6. Checks

- [ ] The type fits the information (not a flowchart by default).
- [ ] No more than about ten nodes per diagram without subgraphs; split above thirty.
- [ ] Labels are short; no emoji on nodes.
- [ ] A title and description, or a sentence above the code block, say what it shows.
- [ ] It renders at the destination and at its version, or an image with a text description is supplied.
- [ ] The source is kept with any exported image.
- [ ] Every relationship in the diagram was checked against the code or the source it summarises.
