# Launches

Read this when the person plans a product or feature launch, asks whether it is ready, when to announce, how to get noticed, or how to turn shipped changes into announcements. For marketing after launch is settled, use the other references in this skill. Nothing here publishes on its own: every post, email and page is drafted. A request to send or publish one of them is the yes for exactly that item: say in one line what goes where, do it, report. Ask only when the request is wider (another channel, another audience).

Read the context file first (see `positioning-and-context.md`).

## 1. Philosophy

A strong launch is not one day. It is a set of moments: get the product into hands early, learn from real feedback, make some noise at each stage, and build momentum that compounds. Every new feature is a chance to be seen again.

## 2. Readiness gate: is it worth launching?

Launch mechanics only pay off if what you launch is worth launching. Two failures sit at opposite ends:

- **Stealth mode**: launching too late. Polishing in private and waiting for perfection. It never ships and nobody learns you exist.
- **One more feature**: never launching. Every date slides for one more thing.

The way between is **simple, lovable, complete**:

- **Simple**: it does one thing. One clear job, done well.
- **Lovable**: people want to use it, not just put up with it. If nobody would miss it, it is not lovable yet.
- **Complete**: a whole experience for that one thing, with no obvious holes. Complete at its chosen scope, not a teaser of a bigger promise.

Quick check:

- [ ] Does it do one clearly defined thing?
- [ ] Would a target user choose to use it?
- [ ] Is that one thing a whole experience?
- [ ] Are you polishing past this bar? Then stop. You are in stealth mode. Ship.
- [ ] Are you still adding scope? Then stop. Cut back to the bar.

If it fails, cut scope until one thing is lovable and complete, then launch that. Then run the plan-testing attacks (see the `plan-product` skill): the launch-blocking risks must be closed.

## 3. Three kinds of channel

Everything should lead back to channels you own.

| Kind | What it is | How to use it |
|---|---|---|
| Owned | Your email list, site, blog, community. Direct access, no algorithm | Start with one or two that suit the audience. They get stronger over time |
| Rented | Social platforms, app stores, video sites, forums. Visibility you do not control | Pick one or two where your audience is. Use them to bring people to owned channels. Rented channels give speed, not stability |
| Borrowed | Someone else's audience: guest posts, interviews, joint events, talks, partners | Be proactive: list the people your audience follows; propose a win-win; measure overlap. Borrowed attention only helps if you turn it into an owned relationship |

## 4. Five phases

1. **Internal launch.** Recruit early users one by one to test for free. Collect feedback on gaps. The product need only be good enough to demonstrate. Goal: check the core with friendly users.
2. **Alpha.** Put it in front of outside users in a controlled way. A landing page with an early-access form. Announce it exists. Invite people one at a time. It works in production even if it changes. Goal: first outside check and a waiting list.
3. **Beta.** Widen early access and create outside interest. Work through the list (some free, some paid). Tease the problems you solve. Invite friends, advisers and influencers to try and share. Options: a "coming soon" page or waiting list, a "beta" mark in the product, email invites, an early-access switch for experimental features. Goal: buzz and sharper product.
4. **Early access.** Move from small tests to controlled growth. Show screenshots, short clips and demos. Collect numbers and notes. Run research with engaged users (a credit as thanks). Optionally run a product-market-fit survey to sharpen the message. Expand by sending invites in batches (5 to 10 percent at a time) or by opening to everyone under an early-access label. Goal: check at scale.
5. **Full launch.** Open self-serve signup. Start charging if you have not. Announce general availability everywhere. Touchpoints: customer email, in-product notes and tours, a site banner, a "new" mark in navigation, a blog post, social posts, launch directories and communities. Goal: the most visibility and conversion to paying users.

## 5. Launch directories and communities

Posting a launch to a directory of new products can bring early adopters, a credibility bump, press and links. It is not magic. The traffic spike is short, ranking is competitive, and it needs preparation.

Before the day: build relationships in the community first and give value before you ask; improve the listing (a clear tagline, good visuals, a short demo); study past launches to see what worked; prepare the team for a day of replies.

On the day: treat it as an all-day event; answer every comment promptly; start discussion; ask your existing audience to take part (honestly, with no pressure for fake votes); send traffic to your own site to capture signups.

After: follow up with everyone who engaged; turn visitors into email subscribers; continue the momentum with content.

Do not ask people to vote in exchange for gifts, do not post from fake accounts, and do not copy a directory's text into your site without checking its terms.

## 6. After launch

- **Teach new users**: an automated welcome series on key features and uses.
- **Repeat the launch** in your regular roundup email for people who missed it.
- **Differentiate**: publish comparison pages that are fair and checkable.
- **Update the site**: add sections about the new product or feature in the right places.
- **Let people try first**: an interactive demo, a short video, a test account.
- **Keep going**: it is easier to build on momentum than to start again.

## 7. Ongoing launches: how much to announce

| Update size | Examples | Output |
|---|---|---|
| Major | A new feature, a product overhaul | A campaign across several channels: blog post, email, in-product message, social |
| Medium | A new integration, a visible interface improvement, a speed-up customers can feel | A targeted announcement: email to the segment, an in-product banner |
| Minor | Fixes and polish | A changelog line, batched. Signals active care. Does not dominate marketing |

Stagger releases rather than shipping every announcement at once. Reuse what worked before. Keep engaging with email, social and in-product messages. Even a small changelog reminds customers the product is alive.

## 8. From shipped code to announcements

This section turns what shipped into marketing drafts. Changelogs and release notes are `ship-releases`.

Most updates never get marketed, because the engineers wrote for each other and marketing hears late. An agent that can read the product repository can close that gap each week: read what shipped, decide what is worth saying, and draft it in customer language.

**Inputs** for the chosen window (usually a week, or since the last release tag): merged change requests with their descriptions and linked issues (these explain why better than commit messages); the commit list for anything merged without a request; the changed files where a title does not show the effect for users; release notes or tags; and which features are live for customers, against merged behind a switch. Only announce what customers can use today. Anything behind a flag, in internal beta or not deployed waits.

**Translate before you write.** Engineers describe what changed in the code. Customers care what changed for them. For each change write one line: "You can now ___" or "___ no longer ___". If you cannot fill that in, customers will not notice the change. Refactors, dependency updates, build and test changes appear in no marketing output.

Group the visible changes by size (section 7). Several medium changes with one theme can become one major story ("five improvements to reporting").

**Ground every claim in the change.**

- Say what the change does, not what it might do for someone. "Exports now include custom fields", not "unlock deeper insights".
- Use numbers only if they come from the change itself (a measured speed-up in the request). Never invent customer results, adoption or impact.
- If a change is partial ("phase 1", "first step toward"), the announcement says so.
- Credit the user who asked for a feature only where the team does that and the user agreed.

**Watch for claims that just became wrong.** A shipped change can make existing marketing false: a new limit, a renamed plan, a removed integration, a price change. Check the site, docs, comparison pages and ads. New capabilities can also open new search demand: a new integration may deserve its own page; a feature may answer queries you could not win before. Add them to the content backlog.

**Weekly digest format**

```
## Shipped: <date range>

### For customers
- [Major] You can now ... (change #123)
- [Medium] You can now ... (change #130)
- [Minor] Fixed ... (changes #131, #134)

### Changelog entry
Written with `ship-releases`, `references/release-notes.md` (format, headings, claim ledger).

### Drafts
- Blog post: working title, angle, who it is for
- Email: subject options -> segment
- Social: one post per major or medium change, built on its single most useful detail
- In-product: message and where it appears

### Pages to update
- <page>: <statement that is now wrong or incomplete>

### New content chances
- <query or comparison the change makes winnable>
```

The changelog and the release notes themselves (format, headings, claim ledger, store "what's new" text) belong to `ship-releases`, `references/release-notes.md`; this section covers the marketing drafts built on them. Blog post (major only): the customer's problem, what changed, how to use it with screenshots, who it is for. Email: lead with the change for that segment; one button to the feature. Social: one concrete detail per post with a screenshot or a short clip. Release titles follow the project's own rule.

Drafts are staged for a person to review. They go out only on a request to send them (see the top of this file).

## 9. Site launch checks

Run these before and right after a new site, a redesign, a platform move or a big new section goes live. Launches fail quietly when the site underneath breaks.

**Before the switch**

Content and links
- [ ] Every planned page exists with final copy (no filler text, no "to be decided", no test prices)
- [ ] Crawl the staging site for broken internal links and missing images
- [ ] Legal pages (privacy, terms, cookies) are present and current
- [ ] Contact details, prices and plan names match what sales and support say

Forms and conversions
- [ ] Submit every form with a test entry and confirm it reaches the inbox or system it should
- [ ] Confirmation messages and redirects work, spam protection does not block real submissions
- [ ] Conversion tracking fires on the confirmed submission, not the button click
- [ ] Analytics is installed once on every page, with internal traffic filtered
- [ ] The consent banner works and tags respect it

Search
- [ ] Every page has a unique title, meta description and one main heading
- [ ] Canonical tags point to the production domain, not staging
- [ ] Staging is blocked from indexing or password-protected, and production is not. A common launch-day failure is shipping the staging block
- [ ] The robots file allows what should be indexed; the sitemap lists production addresses
- [ ] Structured data validates (see `structured-data.md`)
- [ ] For a move: the redirect map is loaded and tested on a sample of old addresses

Performance and access
- [ ] Core Web Vitals are acceptable on the key templates, on mobile
- [ ] Pages work on mobile, in Safari, and inside the in-app browsers of social apps
- [ ] Images have alt text; forms have labels; the keyboard works
- [ ] Sharing previews (title, image) render right

Rollback
- [ ] You know how to roll back on this platform, and someone has done it once
- [ ] DNS cache time was lowered a day ahead if the switch changes DNS

**At the switch**
- [ ] Deploy redirects at the same moment as the new site
- [ ] HTTPS works on every host name; the bare domain and the www form redirect to one
- [ ] Load the top ten pages by traffic and check content, title, canonical and a 200 status
- [ ] Submit one real form and confirm it arrives everywhere it should
- [ ] Submit the sitemap to the search consoles
- [ ] Re-check that production is not blocked from indexing

**The first two weeks**
- [ ] Watch coverage and missing pages daily for a week, then weekly; fix missing redirects as they show
- [ ] Compare traffic and conversions to the same period before, page by page, not only in total
- [ ] Confirm conversions arrive in each advertising system at the expected rate
- [ ] Fix internal links that still point at redirected addresses
- [ ] Collect the bugs the team and customers report; decide what is urgent

## 10. Launch checklist

**Pre-launch**
- [ ] A landing page with a clear value statement
- [ ] An email capture or waiting list
- [ ] An early-access list
- [ ] Owned channels set up (email, blog, community)
- [ ] Rented channel profiles prepared
- [ ] Borrowed channel chances identified
- [ ] Directory listing prepared (if used)
- [ ] Launch assets (screenshots, demo clip)
- [ ] Onboarding flow ready
- [ ] Analytics in place
- [ ] Site checks done if the launch includes a new site or move

**Launch day**
- [ ] Announcement email to the list (sent by the person)
- [ ] Blog post published
- [ ] Social posts scheduled and posted
- [ ] In-product announcement for current users
- [ ] Site banner active
- [ ] The team is ready to reply
- [ ] Watch for problems and feedback

**Post-launch**
- [ ] Onboarding emails active
- [ ] Follow up with engaged prospects
- [ ] Roundup email includes the announcement
- [ ] Comparison pages published
- [ ] Interactive demo made
- [ ] Gather and act on feedback
- [ ] Plan the next launch moment

Questions to ask: What is launching (product, major feature, minor update)? How large is the audience and how engaged? Which owned channels exist (list size, traffic, community)? What is the timeline? Has the team launched before, and what worked? Is a launch directory in play, and how prepared is it?
