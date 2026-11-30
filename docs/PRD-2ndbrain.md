# 2ndbrain product requirements

**Status:** Proposed

**Project owner:** Personal

**Tracking:** [sgnd/2ndbrain#1](https://github.com/sgnd/2ndbrain/issues/1)

## 1. Summary

2ndbrain is a public template and self-hosted knowledge workspace for companies. It keeps shared company and project context in portable Markdown files, assigns employees read and update permissions, and lets compatible AI clients retrieve only what the requesting employee may read. The first pilot targets one company and one project. It does not migrate BrainOS.

## 2. Background

The owner clarified the goal: employees in one company should share a project's knowledge so an AI client can read the same approved context. The company needs to decide who may read, update, and administer that context. A personal vault does not solve this by itself. Shared storage needs employee identity and permission checks at the service boundary.

The Model Context Protocol (MCP) is an open standard for connecting AI applications to tools and data sources. Its documentation lists clients including Claude, ChatGPT, VS Code, and Cursor. MCP offers a shared integration path, but does not provide company identity or access control by itself. VS Code warns that a local MCP server can run code with the user's machine permissions. OpenAI warns that a malicious MCP server can expose information placed in model context. 2ndbrain must authenticate the employee and enforce project permissions before returning any context.

Khoj can search and chat with personal documents, supports several clients, and can be self-hosted. AnythingLLM offers local desktop and self-hosted options with document retrieval. Mem0 offers self-hosted memory as a library or server for AI agents. The product hypothesis is that teams need shared, project-scoped knowledge with explicit employee permissions and AI-client choice, rather than another chat interface. This distinction needs validation with a company pilot.

Sources checked on 2026-11-30:

- [MCP introduction](https://modelcontextprotocol.io/introduction)
- [VS Code MCP server guidance](https://code.visualstudio.com/docs/agent-customization/mcp-servers)
- [OpenAI MCP server guidance](https://developers.openai.com/api/docs/guides/tools-connectors-mcp)
- [Khoj overview](https://docs.khoj.dev/) and [self-hosting guide](https://docs.khoj.dev/get-started/setup)
- [AnythingLLM overview](https://docs.anythingllm.com/introduction) and [desktop installation overview](https://docs.anythingllm.com/installation-desktop/overview)
- [Mem0 open-source overview](https://docs.mem0.ai/open-source/overview)

## 3. Objective

Help a company maintain project context once and let employees reuse it across compatible AI clients, without repeatedly pasting the same background. The product follows the open-source and self-hosted-first standard. A managed cloud service is a later option.

The first pilot will use a separate self-hosted workspace, not the BrainOS vault, for one company and one project. The targets below are proposed pilot thresholds, not market benchmarks:

- Reduce repeated-context reminders by at least 50%. Before the pilot, choose 10 recurring project tasks and manually count how often participating employees re-enter a project fact during one baseline week and two pilot weeks. Record counts only, not prompt or note content.
- Return the correct cited note for at least 18 of 20 known-answer questions.
- Let employees with access search the same project knowledge from VS Code and Cursor without copying notes into separate stores.
- Return no notes and accept no changes when the requesting employee lacks the required project permission.
- Attribute every accepted context change to an employee and retain a way to review or restore the previous version.
- Keep the self-hosted service private. The employee's AI client may send authorized excerpts to its model provider.

## 4. Market segment

The first segment is a company team that repeats project context across employees and AI clients, and needs different people to read or update shared knowledge. The first pilot assumes the company can run a self-hosted service and provide an employee identity source. Broader compatibility with hosted chats that cannot connect to local or authenticated tools is not promised.

## 5. Value proposition

- **Who:** Employees on a company team that shares project work across multiple AI clients.
- **Why:** They need an AI assistant to use the project's current context without each employee teaching it again.
- **What before:** Employees repeat facts in chats or keep copies in separate tools, with unclear ownership and access.
- **How:** 2ndbrain stores shared Markdown by company and project, enforces employee roles, and gives compatible AI clients a narrow read interface.
- **What after:** Employees get cited answers from the same authorized project knowledge. Editors update the shared source once.
- **Alternatives:** Shared drives, manual context in chats, provider-specific team memory, Khoj, AnythingLLM, and Mem0. 2ndbrain's hypothesis is that explicit project roles and portable Markdown offer a useful combination.

## 6. Solution

The public repository will contain the Markdown template, a Go CLI, a self-hosted team service, a local MCP connector, an `AGENTS.md`, and `skills/2ndbrain/SKILL.md`. The service stores company knowledge privately. It authenticates each employee and checks project permissions before it returns or changes a note. The public template never contains company data.

The first pilot includes:

- One self-hosted company workspace and one shared project.
- Per-project `Admin`, `Editor`, and `Reader` roles. Admins manage members and roles; editors read and update context; readers can only read.
- Markdown as the portable source of truth, with local full-text indexing on the self-hosted service.
- A local MCP connector for tested AI clients. The server applies the employee's permissions to every search and read.
- Read-only AI access. Employees with the Editor role update context through the CLI; AI-generated changes are out of scope.
- Citations with each result, explicit no-match and denied responses, and an audit record for each accepted change.
- Setup and safety documentation for each client that passes integration tests.

The pilot excludes managed cloud hosting, cross-company sharing, AI writes, company-wide knowledge inheritance across projects, vector embeddings, automatic chat-history ingestion, PDF or image extraction, a graphical admin app, and migration from BrainOS.

## 7. Assumptions and open questions

The plan assumes that the pilot company can run a self-hosted service and provide an identity source compatible with OIDC. Confirm the identity provider before implementation. It also assumes a small pilot can manage members and update notes through the CLI; if that blocks employee adoption, a minimal web interface becomes a release requirement.

The plan assumes that access is assigned per project and that company-wide knowledge will be a separate scope with explicit permissions. The pilot will validate this model before adding multiple projects. Local full-text search is the first retrieval method; the 20-question benchmark will show whether semantic retrieval is needed.

## 8. Release

Release `v0.1.0` is a self-hosted pilot for one company and one project. Employees sign in, receive a project role, and query shared Markdown through tested AI clients. Ship only after the role matrix, cited retrieval, audit trail, restore path, and CLI tests pass on macOS, Linux, and Windows.

The next phases add multiple projects, a separate company-wide knowledge scope, stronger history and approval controls, and a web interface if the pilot shows the CLI is too difficult. More AI clients and optional managed cloud follow only after self-hosted access control is proven. Any BrainOS migration remains a separate task and will not begin until the owner gives instructions.
