# On-device language models in Swift apps

Read this when you add text generation, extraction or tool calling that runs on the device through Apple's on-device model framework. API names and limits change with releases: check the framework's documentation for the SDK in use before you depend on a name or a number below, and say so when you could not.

## Contents

- When it fits
- Check availability first
- Sessions
- Structured output
- Tools
- Streaming into SwiftUI
- Limits and design choices
- Mistakes to avoid
- Checklist

## When it fits

- Privacy-sensitive text work that must stay on the device.
- Features that must work offline.
- Short generation, summaries, extraction of structured data from natural language, small assistants with a few tools.

It is not for long documents (the context window is small), exact facts the model cannot know, or work that needs the newest knowledge.

## Check availability first

The model is not always present: the device may not be eligible, the feature may be off in Settings, or the model may still be downloading. Handle every case and give the user a clear message.

```swift
struct AssistView: View {
    private var model = SystemLanguageModel.default

    var body: some View {
        switch model.availability {
        case .available:
            Content()
        case .unavailable(.deviceNotEligible):
            Text("This device does not support the feature.")
        case .unavailable(.appleIntelligenceNotEnabled):
            Text("Turn the feature on in Settings.")
        case .unavailable(.modelNotReady):
            Text("The model is still downloading.")
        case .unavailable:
            Text("The model is not available right now.")
        }
    }
}
```

Use user-facing text through the localisation resources of the project (see `swift-language.md`). The strings above are examples.

## Sessions

- A single-turn request: create a new `LanguageModelSession`, call `respond(to:)`, read `response.content`.
- A conversation: keep and reuse one session so it holds the context.
- A session handles one request at a time. Check whether it is responding before you send another, or use several sessions.
- Instructions set the role and the style ("You are a cooking assistant. Keep answers short.") and take priority over prompts. Add safety wording for requests the feature must refuse.
- Tune with generation options such as temperature (higher is more varied).
- Treat prompt text that comes from users as untrusted input.

## Structured output

Ask for a Swift type instead of parsing text. Mark the type generable and describe fields with guides:

```swift
@Generable(description: "A short profile of a pet")
struct PetProfile {
    var name: String

    @Guide(description: "Age in years", .range(0...30))
    var age: Int

    @Guide(description: "One sentence about its personality")
    var summary: String
}

let response = try await session.respond(to: "Make up a rescue cat", generating: PetProfile.self)
let profile = response.content
```

Guides can constrain numeric ranges and array counts. Structured output has stronger guarantees than parsing free text.

## Tools

A tool lets the model call your code for facts and actions (search, lookup, compute).

```swift
struct RecipeSearch: Tool {
    let name = "recipe_search"
    let description = "Search recipes by term and return a short list."

    @Generable
    struct Arguments {
        var searchTerm: String
        var limit: Int
    }

    func call(arguments: Arguments) async throws -> ToolOutput {  // verify the return type in the SDK
        let hits = await Recipes.search(arguments.searchTerm, limit: arguments.limit)
        return .string(hits.map { "- \($0.name)" }.joined(separator: "\n"))
    }
}

let session = LanguageModelSession(tools: [RecipeSearch()])
```

- **Verify before you copy.** The tool example and the streaming example below come from a third-party guide, not from Apple's documentation, and are unverified here. Check `Tool.call(arguments:)` (its return type may be an associated `Output` type instead of `ToolOutput`) and the element type of `streamResponse(to:generating:)` (it may be a snapshot wrapper with a `.content` property instead of the partial value itself) in the SDK you build against. All other API names on this page need the same check.
- A tool runs your code with model-chosen arguments. Validate them and bound them (limits, allowed values). A tool that deletes, sends or pays must ask the person first. Do not give the model such a tool without a confirmation step in the UI.
- Catch the session's tool-call error to handle a failing tool, and show a plain message.

## Streaming into SwiftUI

Streaming gives snapshots: each one is a complete partial value whose properties are optional (a "partially generated" version of your type).

```swift
@State private var partial: TripIdeas.PartiallyGenerated?
@State private var failure: String?

var body: some View {
    List(partial?.ideas ?? [], id: \.self) { Text($0) }
        .overlay { if let failure { Text(failure) } }
        .task {
            do {
                let stream = session.streamResponse(to: prompt, generating: TripIdeas.self)
                for try await snapshot in stream { partial = snapshot }  // verify: may need snapshot.content
            } catch {
                failure = error.localizedDescription
            }
        }
}
```

`.task` cancels the stream when the view goes away.

## Limits and design choices

| Choice | Reason |
|---|---|
| Run on the device | Privacy and offline use |
| Small context window | The window covers instructions, prompt and output together. Check the documented size for the SDK in use. Split large inputs into chunks across sessions |
| Snapshot streaming | Fits structured output and UI updates |
| One request per session at a time | Avoid overlapping requests |
| Read the result from `response.content` | The documented property |

## Mistakes to avoid

- Creating a session without checking availability.
- Sending inputs that exceed the context window.
- Sending concurrent requests on one session.
- Parsing free text when a generable type would do.
- Packing several steps into one prompt. Split into focused prompts.
- Assuming the model is always present.
- Giving tools irreversible power without a confirmation step.
- Treating output as a fact. Show it as generated, and let the user check.

## Checklist

- [ ] Every availability case is handled, with a user-facing message.
- [ ] Inputs are bounded to the documented context size.
- [ ] Structured output is used where the result feeds code.
- [ ] Tool arguments are validated; risky tools need a confirmation step.
- [ ] Streaming work is cancelled when the view goes away.
- [ ] API names and limits were checked against the SDK in use, or flagged as unverified.
