---
title: Readable journey alias redaction
domain: data
status: active
last_updated: 2026-12-13
sources:
  - app/services/journeys/address_words.rb
  - app/services/journeys/redactor.rb
  - config/initializers/filter_parameter_logging.rb
  - docs/email-insights/publication.md
source_hash: 7662c52f164d9ca5
---

# Readable journey alias redaction

## What it is

A readable journey alias is any two different words from the 2,000-word list in `Journeys::AddressWords`, joined by one hyphen (`maple-lantern`), with or without a domain. `Journeys::Redactor` treats every such pair as a tracking address, whether or not a profile uses it. It removes the pair from stored evidence and rejects it in public copy. Hexadecimal aliases and full email addresses keep their existing rules.

## Why it exists

Readable addresses are easy to repeat, so a pair in a subject, body, label or published report would identify one signup to its sender. The rule has to hold wherever the text can reach a reader or a log. Since EMA-12, `JourneyProfile.draw_address` issues exactly this grammar, so every new address is covered by the rule.

## Where it lives

- `app/services/journeys/address_words.rb` — `WORDS` (exactly 2,000 distinct lowercase words) and `SET`.
- `app/services/journeys/redactor.rb` — `clean`, `safe?` and `message`. `READABLE` holds the boundary grammar. `projections` returns seven views (`[literal, joined, compact, tagless, bare, tree, flat]`) after decoding percent and entity encodings. `joined` and `compact` remove tags with the plain `MARKUP` rule. `tagless` and `bare` remove them with `ELEMENT`, which reads comments and quoted attribute values as a browser does. `tree` is the decoded `Nokogiri::HTML5.fragment(...).text` from `tree_text`, so text that tree construction moves (stray table text goes before the table) is read in browser order; it is nil, and fails closed, when the parser raises `ArgumentError`. `compact`, `bare` and `flat` also remove whitespace. `decode` reads character references the way a browser does: after `CGI.unescapeHTML` it sends leftovers (HTML5 names such as `&NewLine;`, references without a semicolon such as `&#45`) to `Nokogiri::HTML5.fragment` through `references`. `glued_pairs` reads each window of glued chunks twice, as written and with the whitespace that decoding adds removed again; `strike_glue` strikes the settled form only when the pair shows in that form alone.
- `config/initializers/filter_parameter_logging.rb` — filters `label`, `brand` and `edition` in every controller, beside the Postmark, `subject` and `body` filters.
- `docs/email-insights/publication.md` — operator-facing rule, false positives and screenshot limits.
- Dependants that call the redactor: `Journeys::Inbound`, the journeys API `event` action, `JourneyProfile` label validation, `JourneyReport` brand validation, `Journeys::Edition`, `Journeys::EditionPrompt` and the report view `app/views/reports/_messages.html.erb`.

## How to extend it

1. Send any new text that reaches stored evidence or public output through `Redactor.clean` or `Redactor.message`. Reject unsafe public names or copy with `Redactor.safe?`; do not rename them.
2. Change the vocabulary only in `AddressWords::WORDS`. Keep words neutral and common, and leave out words that often form compounds in marketing copy.
3. Judge the pair rule on the joined text a reader sees, not on pieces. A letter, digit, underscore or hyphen beside the pair makes another word, so `maple-lantern-extra`, `1maple-lantern` and `maple-maple` stay readable.
4. In `message`, run pair detection on text nodes and alt text in rendering order, before and after masking. Do not run it on the spaced rendered visible text: the renderer adds a space after every node, which turns the nonmatch `1maple-lantern` into a bounded pair. Do check that the rendered text keeps that order: `reordered?` compares the reparsed output with the checked reading, both without whitespace, and any difference sends the email to the plain-text fallback.
5. Shorten any new text with `clip` and never with `first`, `truncate` or a plain slice. It cuts at whitespace, because a cut inside `maple-lantern-extra` would make a pair. It also drops trailing words while the whitespace-free, decoded tail is a bounded pair, because the renderer puts spaces between inline nodes (`.maple-lantern -extra`). Every existing cut calls it: the 250-character email subject in `Journeys::Inbound` and the 5,000-character observation body in the journeys API `event` action (both after `clean`), the 260-character report excerpt in `reports/_messages` (`clip(body, 257)` plus `...`, only for longer bodies) and the 1,200-character evidence excerpt in `Journeys::EditionPrompt`. A cut that finds no safe word returns `""`; each caller keeps its own fallback (`Untitled email`, a bare `...` or empty text).
6. Add every new public input name to the log parameter filter before validation runs, so rejected input is never logged.

## Common pitfalls

- Ordinary compounds of two list words (`pine-cone`) and two list words around a spaced hyphen (`garden - lantern`) are redacted. This is accepted; the answer is to reword.
- Decoding must repeat after whitespace and tags are removed, or `maple%<b> 2D</b>lantern` slips through. The decode is bounded and fails closed to `[redacted]`.
- A tag regex that stops at the first `>` misses `ma<b title='>'>ple</b>-lantern`, because a quoted attribute may hold `>`. Detect on both the `MARKUP` and the `ELEMENT` views, as `projections` does. `ELEMENT` uses atomic groups to stay linear on hostile input.
- No tag regex models HTML tree construction. `<table><tr><td>-lantern</td></tr>maple</table>` reads `-lanternmaple` with tags removed, but a browser shows `maple-lantern`. Keep the parser's own reading (`tree` and `flat`) among the detection and strike views.
- Rendering can move text too. The renderer writes unknown tags as `span`, and the parser moves a span out of a table when it reads the output again: `<table><tbody><tr><td>-lantern</td></tr></tbody><caption>maple</caption></table>` renders as `maple -lantern`. Checks on the source tree do not cover the output, so keep the `reordered?` check when the renderer changes.
- Hexadecimal aliases need the same normalization as pairs. Check hex on the whitespace-free view decoded again (`squeezed`, `HEX` in `identifying?`, `strike_ids`), or `ei-01234567%<b>38</b>9abc…` reassembles after removing tags and whitespace. Checking only the joined view or only the raw fragments misses it.
- Removing whitespace once is not enough: decoding can introduce more whitespace (`% 25% 2038`). `squeezed` repeats removal and decoding until the text is stable and returns nil when it does not settle; nil counts as identifying. `hides_id?` checks `ADDRESS` on `squeezed`, `compact`, `bare` and `flat`, and `strike_ids` masks the settled glued form so the spacing around it survives.
- The same repeat applies to readable pairs, not only hex. `maple% 25% 202Dlantern; 15% off` must lose only the pair. Judge each window with `glued_pairs` (both readings) and strike with `strike_glue`; striking the whole compact view would give `[redacted];15%off;…` and lose the offers' spacing.
- `CGI.unescapeHTML` is not what a reader's browser shows. `maple-&NewLine;lantern` and `maple&#45lantern` (no semicolon) are pairs to a browser. Decode through `references` and check detection against `Nokogiri::HTML5.fragment(...).text`, not a CGI-only oracle.
- Whitespace-only clipping is not enough. Judge a cut on the joined, decoded tail, not on the rendered spacing.
- A whole-message fallback that drops every nonmatch fails the requirement to keep surrounding prose such as `15% off`. Use boundary-aware checks and keep the spacing of the plain-text fallback.
- Text drawn inside images is not read. Screenshots show the cleaned document only, so the reviewer check stays required.

## See also

- [`data-journey-address-reservations.md`](data-journey-address-reservations.md) — permanent reservations for issued addresses.
- `docs/email-insights/publication.md` — publication workflow and evidence handling.
