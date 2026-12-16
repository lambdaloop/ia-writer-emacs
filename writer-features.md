# What makes iA Writer a joy to write in — and how to get it in Emacs

Research notes for an Emacs writing setup that covers both **Markdown** and **Org**. It lists what iA Writer does, *why* it does it (in iA's own words where possible), and what the Emacs equivalent would be.

Sources are mostly iA's own support pages and design essays (ia.net/writer, ia.net/topics/…), plus reviews. Links are at the end.

---

## 0. The philosophy (the part that matters most)
Let's write a bit more 

iA Writer isn't good because of any one feature. It's good because of a few beliefs it holds very consistently:

1. **"Keep your hands on the keys and your mind in the text."** That's the slogan, and every feature follows from it. There are no buttons, popups or title bar while you type. Formatting is done with Markdown characters, not menus.
2. **Fewer features, by design.** "Every feature in iA Writer earns its place. Nothing competes with your words." iA describes the product's arc as *raw → cooked → sushi*: the 2010 version was raw, feature requests made it complex, and they keep working to get back to simple without losing capability. "Features as such are not evil, the devil is in making sure that they stay a detail."
3. **Separate writing from formatting.** "Write first, style later." Word processors make you think about *how it looks* rather than *what to say* (iA's essay calls this the "formatting fetish"). In the editor you see the text. In Preview you see the layout. The two are never mixed.
4. **Plain text, forever.** Files are ordinary `.md`/`.txt`. "The text *is* the source." Plain text has no lock-in, works on every platform, copy-pastes without loss, and will still open in 50 years. Even Authorship metadata is stored as a readable plain-text block at the end of the file.
5. **Never hide the markup — style it.** iA refuses WYSIWYG Markdown. The `#`, `*` and `_` stay visible but are dimmed and styled, and *italic* and **bold** really render as italic and bold. Gruber (who created Markdown) calls iA "the gold standard for Markdown syntax styling … and, my very favorite touch, outdented #'s for headings." Hiding the markup turns Markdown into a format and brings back all the rich-text problems.
6. **No settings to fiddle with.** For seven years there was one font at one size. "One of the main procrastinations in text editors is fumbling with fonts." Typeface, size, measure, leading and contrast were chosen by typographers so you don't have to. Even now the choices are tiny: three fonts, three line lengths, light or dark.
7. **The tool asks questions; it doesn't take over.** Style Check "doesn't tell you what to do. It asks you to rethink." Syntax Highlight only shows parts of speech. Nothing is ever auto-deleted, and there is no AI rewriting. "Writing is thinking. A writing app that thinks for you is a robot that does your jogging."
8. **Calm.** Users keep using the same words: *calm, quiet, relaxing, elegant, like a typewriter, a sharp knife*. The app is meant to "disappear while you work." It has also been praised as friendly to people with ADHD and dyslexia, because it removes decisions and visual noise.

> Emacs takeaway: the hard part isn't writing the features. It's having the **discipline to hide everything else**: one good font, one comfortable column, dimmed markup, no mode-line clutter, and every tool off by default and one keystroke away.

---

## 1. Typography and the look of the page

This is the most underrated part of iA Writer. Most of the "it just feels nice" comes from typography.

### 1.1 A writing font: monospace → Duospace
From iA's essay *In Search of the Perfect Writing Font*:

- **Honest shape.** A proportional font says "this is almost done". Monospace says "this is work in progress". "This is not about how it looks, but what it says." A raw draft in a polished font is intimidating.
- **Writing pace, not reading pace.** Proportional fonts are tuned for fast reading. Monospace slows you down a little, and every keystroke gives the same amount of visible progress, which feels productive and relaxing.
- **Discernibility.** Wide word spaces and a regular grid make typos and individual words easy to spot (the same reason programmers use monospace).
- **Duospace compromise.** iA Writer Duo gives m, M, w and W 150% width and keeps everything else mono. You keep nearly all the benefits of mono while the text flows better. **Quattro** goes further with four widths but keeps wide word spaces and monospaced punctuation. They also use a **single-storey g** so the text looks more uniform and calmer.
- All three fonts are **modified IBM Plex**. iA's own guidelines say: use IBM Plex if you want something similar, you may install iA fonts for personal use in other editors, but don't redistribute them or build look-alike products.

**Emacs:** use IBM Plex Mono (you already have *BlexMono Nerd Font* installed), or iA Writer Duo/Quattro installed locally for personal use. Write in the `default` face, slightly larger than your coding size. Optionally use `variable-pitch-mode` with a "quasi-proportional" font (Quattro-like) and keep code/tables in `fixed-pitch` (`mixed-pitch` package).

### 1.2 Size, measure and leading are taken care of for you
- **Large text.** iA's *100% Easy-2-Read standard* argues for large body text. "Seeing the text up close helps you focus when you're crafting prose sentence by sentence."
- **Responsive size instead of a size setting.** On the Mac, the font size scales with window width in three steps, without reflowing the text. iA's suggested uses:
  - *big* for hard writing (it slows you down; pair it with Focus Mode),
  - *medium* for writing and editing,
  - *small* for reading and structural edits ("seeing too much text can lead to fast typing, careless thinking").
- **Line length limit:** 64, 72 or 80 characters, soft-wrapped and centred. Lines never get uncomfortably long.
- **Generous leading** (~1.5) and **muted contrast**: the original was text `#424242` on background `#F5F6F6` with a hint of noise. That's soft, not harsh black on white.
- The variable font "automatically adapts weight, line height, and spacing to window width and font size."

**Emacs:**
- Centred column: `visual-fill-column` or `olivetti`, or plain window margins (built-in `set-window-margins`). Set the width to ~72 characters.
- `visual-line-mode` for soft wrap. Never hard-wrap prose unless you choose to (`auto-fill` is optional).
- `line-spacing` around 0.3–0.5.
- Text scale: `text-scale-adjust` (C-x C-= / C-x C--). A "responsive" version could change `text-scale` from `window-width` in `window-size-change-functions`, with three discrete steps.
- Soft colours: a custom light/dark palette (bg ≈ `#F5F6F6`, fg ≈ `#424242`, dark bg ≈ `#1A1A1A`, fg ≈ `#CCCCCC`).

### 1.3 The blue cursor
"We put a lot of effort into making the cursor blue and bolder to make it easier to find." A bright cyan-blue, thick, rounded caret is iconic. (A Vim port uses `#54D4FF`.) It's also used for the selection and accent colours.

**Emacs:** `(set-face-background 'cursor "#2DB6F5")`, `cursor-type` `(bar . 3)`, `blink-cursor-mode` with a slow blink or none.

### 1.4 Markdown syntax styling (never hidden)
- Markup characters (`#`, `*`, `_`, `` ` ``, `>`, `[ ]`, link URLs) are **dimmed grey**. The content gets the real styling: italic is italic, bold is bold, `==highlight==` gets a pastel background.
- **Outdented heading markers:** the `##` sits in the left margin so heading text lines up with body text. Headings are **not larger**. They're bold, in the same size and font, so the page keeps one calm texture.
- **List markers hang:** wrapped lines in lists and blockquotes indent to the text, not the marker ("Wrapped line indent includes whitespace and Markdown block markers").
- **Completed tasks** `- [x]` are faded and/or struck through.
- HTML tags and comments are dimmed. Code spans/blocks get mono and a subtle tint. Spell check is off inside code.
- Links, #hashtags and wikilinks all share one link style.

**Emacs (Markdown):** `markdown-mode` gives you `markdown-markup-face` (dim it), `markdown-header-face-*` (same height, bold), `markdown-highlighting-face`, `markdown-gfm-checkbox-face`. Turn off `markdown-hide-markup` to match iA's "style, don't hide". For outdented `#`: put the heading markers in the left margin with a `display` `((margin left-margin) "## ")` property, or give the body a `line-prefix`/`wrap-prefix` of N spaces and heading lines a smaller one. Hanging list indent: Emacs 30+ has the built-in `visual-wrap-prefix-mode`, which uses the list marker as the wrap prefix.

**Emacs (Org):** dim `org-meta-line`, `org-block-begin-line`, `org-drawer`, `org-special-keyword`. Keep `org-level-N` at height 1.0, bold. Leave `org-hide-emphasis-markers` nil but dim the markers (or use `org-appear` if you'd like them to show only at point, which is a softer compromise). Outdented stars: the margin trick, or `org-indent-mode`, which already indents body text under headings. `org-hide-leading-stars` gives a similar calm look. Use `org-fontify-done-headline` and `org-fontify-quote-and-verse-blocks`. Checkbox `[X]` lines can be faded with a font-lock rule.

---

## 2. Distraction-free UI ("no chrome")

- No toolbar, ruler or format bar. The title bar and toolbar **fade out when you start typing** and come back when you move the mouse.
- Full screen is recommended ("works best in full-screen, dark mode").
- The only persistent element is a **small stat** in the corner (word count / reading time), and you can hide that too.
- Library (file browser) and Preview are **side panels you slide in/out** (⌃⌘S, ⌘R). Entering Focus Mode dismisses them.
- Light/dark toggle with one shortcut (⌃⌘N).
- No modal dialogs. Autosave every few seconds. No "save?" prompts. New files are **named from their first line**, so you can start writing without picking a filename.

**Emacs:**
- `menu-bar-mode`, `tool-bar-mode`, `scroll-bar-mode` off. `fringe-mode` minimal. `toggle-frame-fullscreen` (F11).
- **Mode line:** replace it with a minimal one (buffer name, a modified dot, word count), or hide it entirely (`mode-line-format nil`) and show stats on demand. A "fading" mode line can be faked: hide it after N seconds idle-while-typing, show it on `M-x`/mouse.
- Header line could hold the filename, dimmed.
- `auto-save-visited-mode` (real autosave to the file, built-in). `save-place-mode` remembers the cursor position.
- `dired` (or `dired-sidebar`/`treemacs`) toggled in a side window = Library.
- Theme toggle bound to a key.
- No bell, no startup screen, `use-short-answers`.

---

## 3. Focus Mode (the signature feature)

Three scopes (⌘D toggles, the scope is chosen in settings):

| Scope | Behaviour |
|---|---|
| **Sentence** | The current sentence stays at full contrast. Everything else is dimmed grey. |
| **Paragraph** | The current paragraph is highlighted. |
| **Typewriter** | No dimming. The cursor line stays **vertically centred**, like the platen of a typewriter. |

Why it works:
- It gives you "a noise-free writing space" and **stops re-reading and tweaking**, the "chaotic loop of crisscross editing, destroying the voice and organic structure of the original thought." That's especially useful for perfectionists and people with ADHD.
- "The idea is to activate it when you get stuck, shutting out everything else." The original 2010 Focus Mode faded everything except the current three lines.
- Your eyes stay in one place, like the line you've just typed on a typewriter (from the NYT review).
- iA says it's for **drafting**, and to turn it off when editing (centring and selection fight each other and make the screen jump).

**Emacs:**
- Dimming: the `focus` package (Lars Tveito, NonGNU ELPA; it supports `sentence`/`paragraph`/`sexp` thing-at-point). It's also easy to write yourself: one overlay that dims `(point-min . start)` and another for `(end . point-max)`, updated in `post-command-hook`, using `forward-sentence`/`backward-sentence` or `forward-paragraph`. Set `sentence-end-double-space nil`.
- Org: a "paragraph" should be an Org element (`org-element-at-point`), so list items, src blocks and headlines count as units.
- Typewriter: `centered-cursor-mode`, or built-in: `scroll-preserve-screen-position` plus a `post-command-hook` that runs `(recenter)` (better: only recenter when the line changes, to avoid flicker), or set `scroll-margin` to half the window height with `maximum-scroll-margin` 0.5.
- One "focus" command that cycles off → sentence → paragraph → typewriter, plus a combined "zen" toggle (fullscreen + hide modeline + focus).

---

## 4. Editing aids (opt-in: thinking tools, not correctors)

### 4.1 Syntax Highlight (parts of speech)
Colours **adjectives (brown), nouns (red), adverbs (purple), verbs (blue), conjunctions (green)**. Each class can be toggled on its own (e.g. only adjectives and adverbs to hunt clutter). It appears in the editor only, never in export.

Why (from *Using Parts of Speech to Improve Your Writing*):
- adjectives/adverbs → "kill the monsters" (Stephen King, Strunk & White, Twain);
- repeated nouns → repeat *consciously*;
- conjunctions → expose fake logic ("therefore…");
- weak verbs ("to be", "to have") → passive or nominal style; prefer strong verbs.
- Dyslexic users say the colours make each word easier to tell apart. ADHD users say it aids immersion.

**Emacs:** there's no built-in POS tagger. Options:
1. Shell out to an NLP tool (Python `spaCy`/`nltk`, or a small CLI) on the visible region or current paragraph, then apply overlays. Run it async on idle.
2. A **cheap heuristic**: word lists for conjunctions, common verbs, determiners and "-ly" adverbs. That gets most of the value (adverbs, weak verbs, conjunctions) with no dependencies.
3. Existing packages: `wordsmith-mode` (macOS only), `speech-tagger` (CoreNLP), `pos-tag-highlight` (spaCy).

### 4.2 Style Check (fillers, redundancies, clichés)
- Flags **fillers** ("basically", "pretty much", "sort of"), **redundancies** ("basic fundamentals", "combine together") and **clichés** ("against all odds", "brass tacks").
- Flagged text is **greyed and struck through** so you can *see how the sentence reads without it*. Double-click selects the whole phrase for deletion. Nothing is deleted automatically.
- **Custom patterns** (plain words or `/regex/`) plus exceptions (`-pattern`).
- Local, private, no AI, real-time.
- The philosophy: Strunk's "omit needless words", Orwell's "never use a metaphor … you are used to seeing in print."

**Emacs:**
- A font-lock or overlay minor mode with three word lists that applies a `:strike-through t :foreground grey` face. Users can extend the lists. Add a command that jumps to the next hit and selects it (`M-n`-style navigation), so you can delete it with `C-w`.
- Existing tools: `writegood-mode` (weasel words, passive voice, duplicated words, close in spirit), `flymake-proselint`, `vale` (configurable prose linter with flymake/flycheck integration), `langtool` (grammar).
- Duplicate-word detection ("the the") is cheap and worth having.

### 4.3 Authorship (iA Writer 7+)
- Tracks **who wrote what**: your typing stays in full-contrast black/white, **AI-pasted text is shown in colour (or dimmed)**, other humans in pastel tones, reference material dimmed.
- "Paste as AI/Reference", "Mark selection as …", and "Paste edits from …" (diffs the pasted version and attributes only the changes).
- As you retype AI text, it becomes yours, and you can watch it turn black. "You got help, now get to work. Don't let AI speak for you."
- Stored as **Markdown Annotations**, an open spec: a `---` … `...` block at the end of the file with a SHA-256 hash and grapheme-range lists such as `@Human: 0,20 33,4` and `&AI: 20,13`. Other tools see it as plain text.

**Emacs:** this is a nice-to-have and fun to build. Store the author as a **text property** (`ia-author`). `yank` variants `ia-yank-as-ai`/`ia-yank-as-reference` set it. Self-inserted text has no property, so it reads as "you". Font-lock dims or colours by property. Saving/loading via the annotation block is optional (`write-region-annotate-functions`/`after-insert-file-functions`, or a sidecar file). For a prototype, a session-only version (properties, not persisted) already shows the idea.

---

## 5. Markdown niceties while typing ("smart automation")

- **Smart lists:** RET continues the list (`-`, `1.`, `- [ ]`, `>`), and RET on an empty item ends it. Numbers increment.
- **Smart Quotes / Smart Dashes** (optional): curly quotes as you type, `--` → em dash. Off in code. (Originally *disabled* on Erik Spiekermann's advice, "to keep you focused on what you say and not how you type". It's now a choice.) "Smart punctuation" can also be applied only at export.
- **Auto-pair and wrap brackets:** typing `[` inserts `[]`. With a selection, typing `[`, `*` or `_` wraps it.
- **Shift+Enter** inserts a hard line break (two trailing spaces).
- **Tab/Shift-Tab** indent and outdent list items. Move lines up/down (⌥⌘↑/↓).
- **Formatting shortcuts** (⌘B bold, ⌘I italic, ⌘K link, ⌘1–6 headings, ⌘J code, ⌃⌘K footnote, ⌥⌘X toggle task, ⇧⌘U highlight, ⌥⌘U strikethrough) — always just insert the markup characters.
- **Smart paste:** fixes spacing around pasted words and avoids doubled list markers.
- **Snippets / text replacement** (abbreviation → text).
- **Smart tables** (Windows/Mac): `=(B1 + B3)` calculations, table reformatting.
- **Sentence navigation:** ⌥⌘←/→ moves by sentence. Selection-aware word count.

**Emacs:**
- `markdown-mode` already does a lot: `M-RET`/`markdown-insert-list-item`, `C-c C-s b/i/c/k`, `C-c C-l` link, `C-c C-x C-x` toggle checkbox, `M-↑/↓` move list items, `M-←/→` promote/demote, `markdown-table-align`. Set `markdown-indent-on-enter 'indent-and-new-item`.
- Org: `M-RET`, `C-c C-c` on checkboxes, `org-emphasize` (`C-c C-x C-f`), `M-arrows`, tables with spreadsheet formulas (Org beats iA's smart tables).
- Built-in: `electric-pair-mode` (auto-pair and wrap), `electric-quote-mode` (curly quotes, built-in), `abbrev-mode` (snippets/text replacement), `M-a`/`M-e`/`M-k` sentence motions.
- **Keep Emacs keys**: don't rebind C-b/C-i. Put iA-style formatting on `C-c` prefixes, or reuse the mode's own keys.

---

## 6. Structure, navigation, long documents

- **Document outline in Quick Search** (iA Writer 8, ⇧⌘O): one box where you type to jump to any heading, filename or text match. "When we write, we don't think in terms of search, navigation, and file management. We think: *Where am I? What have I already said? Where was that word?*"
- **Folding** of sections (Windows).
- **Command palette** (⇧⌘P): every action by name, so no menus are needed.
- `{{TOC}}` generated in Preview. Cross-references to headings.
- **Navigation history:** back/forward between documents (⌃⌘←/→).

**Emacs:**
- `imenu` (built-in; Markdown and Org both support it). With `fido-vertical-mode`/`icomplete-vertical-mode` (built-in) or vertico + consult you get `consult-imenu`, `consult-line`, `consult-ripgrep`, `consult-outline`, which add up to iA's unified Quick Search.
- `outline-minor-mode`/`markdown-cycle`/Org `TAB` for folding. `org-goto`, `org-sparse-tree`.
- `M-x` with a vertical completion UI *is* the command palette. Add `which-key` (built-in since Emacs 30) for discoverability.
- `markdown-toc`, or the Org `#+TOC:` export option.

---

## 7. Library, linking and organisation

- **Library** = your folders (local or cloud). Tree or list view, sortable, with text excerpts.
- **Favorites**, **Smart Folders** (saved searches by text, hashtag, extension, date), **#hashtags** anywhere in text with autocomplete.
- **Wikilinks** `[[note]]` / `[[note|title]]`: autocomplete, ⌘-click or ⌘⏎ to open, and **creates the file if it doesn't exist**. Resolves the nearest match (same folder first). Exported as plain text by default (private connections).
- **Content Blocks / transclusion**: a line containing just `chapter2.md`, `table.csv` or `img.png "caption"` embeds that file in Preview/export. Good for compiling a book from chapters.
- Global search with operators (`AND`/`OR`/`NOT`, `name:`, quotes, `-exclude`).
- Criticism from reviews: the library becomes a "flat pile of files" for big projects. Scrivener/Ulysses handle structure better.

**Emacs:**
- `dired` + `project.el` + `consult-ripgrep` / `rgrep`.
- Wikilinks: `markdown-mode` supports `[[wiki links]]` (`markdown-enable-wiki-links`, `markdown-follow-thing-at-point`, `markdown-wiki-link-search-type`). Org has `[[file:…]]` and `[[*heading]]` natively, plus `org-id`, and `denote` or `org-roam` for note systems.
- Hashtags: an `occur`/ripgrep query for `#tag`. Org tags `:tag:` with `org-tags-view`.
- Transclusion: Org has `#+INCLUDE:` (on export) and the `org-transclusion` package (live). In Markdown, pandoc filters or a tiny preprocessor before preview.

---

## 8. Preview, templates and export (format *after* writing)

- **Preview** in a split or full window (⌘R), live-updating, with sync scrolling. Web and PDF previews.
- **Templates** = HTML/CSS/JS bundles: Modern (sans), Classic (serif), Manuscript (mono/duo/quattro), GitHub. Options for title page, headers/footers, numbered headings, paragraph indent vs. spacing, centred headings. `+++` = page break.
- Export to HTML, PDF, DOCX, Markdown (with content blocks resolved). Copy as HTML or rich text. Publish to WordPress, Ghost, Micro.blog, Medium.
- MultiMarkdown extras: footnotes (inline `[^text]` too), citations, tables, math (KaTeX `$…$`), metadata front matter and `[%variables]`, sub/superscript, `==highlight==`, `// comments` (private, not exported).
- Style Check / Syntax Highlight / Authorship marks never leak into exports.

**Emacs:**
- Markdown: `markdown-live-preview-mode` (uses `eww`/shr inside Emacs), `markdown-command "pandoc …"` (you have pandoc). `pandoc -o file.pdf/docx`, possibly with a nice CSS. `grip-mode` for GitHub-style previews.
- Org: `org-export-dispatch` (`C-c C-e`) → HTML/LaTeX-PDF/ODT/DOCX via `ox-pandoc`. `org-latex-preview`, `org-toggle-inline-images` (`C-c C-x C-v`). Org is far stronger than iA here.
- Preview in a side window with `display-buffer-in-side-window`. Sync scroll is optional.

---

## 9. Stats and goals

- Small stat in the corner: **words, characters, sentences, reading time**, and on the Mac also paragraphs and tasks. **Selection-aware**: select text and the stats describe the selection.
- **Reading time instead of page numbers.** "Page numbers … are pretty much meaningless for digital text. We believe that *reading time* is a more useful measure." The original iPad version also showed *cursor time*: reading time up to the cursor.
- **Writing goal** (Windows): a word target with progress. That matters for ADHD users ("setting a clear goal helps remain focused") and for NaNoWriMo-style challenges.
- Code blocks and links are excluded from stats.

**Emacs:** `count-words` (`M-=`) is already region-aware. Build a mode-line segment that shows `N words · M min`, recomputed on idle (`run-with-idle-timer`), and region-aware when the mark is active. Reading time = words / 200–250 wpm. Goal: a buffer-local `ia-word-goal` showing `1234/2000` or a percentage. Session progress = words added since the file was opened.

---

## 10. Spelling, language, misc

- Spell check uses the OS (Hunspell on Windows). It's disabled in code.
- CJK typography modes. UI in about 10 languages. Syntax Highlight and Style Check work in several languages.
- URL commands and Shortcuts automation. Biometric lock on iOS.

**Emacs:** `flyspell-mode` with hunspell (installed), `ispell-program-name "hunspell"`. Skip code in Markdown (`markdown-mode` sets `flyspell-generic-check-word-predicate`) and Org (`org-mode` does too). Or use the newer built-in-friendly `jinx` package (fast, enchant-based). Spelling should be *off in Focus Mode* to match iA's original "no spelling errors to distract you moving forward."

---

## 11. Markdown vs Org: what changes

| Concern | Markdown (`markdown-mode`) | Org (`org-mode`) |
|---|---|---|
| Philosophy match | Very close to iA: plain, portable, GitHub-friendly | Plain text too, but more powerful and with more syntax noise (drawers, properties, `#+` keywords) |
| Dim markup | `markdown-markup-face`, `markdown-header-delimiter-face` | `org-meta-line`, `org-drawer`, `org-block-begin-line`, emphasis markers via font-lock |
| Headings same size | `markdown-header-face-1..6` `:height 1.0` | `org-level-1..8` `:height 1.0` |
| Outdented markers | margin display property / prefixes | `org-indent-mode` + `org-hide-leading-stars`, or the margin trick |
| Focus "paragraph" | blank-line paragraphs | `org-element` units (paragraph, item, block, headline) |
| Lists continue | `markdown-indent-on-enter 'indent-and-new-item` / `M-RET` | `M-RET`, `org-return` |
| Tasks fade | `markdown-gfm-checkbox-face` + custom rule for `[x]` lines | `org-done`, `org-headline-done`, checkbox rule |
| Links | `[[wikilinks]]`, `[text](url)` | `[[file:…]]`, `[[*Heading]]`, `org-id` |
| Transclusion | via pandoc/preprocessor | `#+INCLUDE`, `org-transclusion` |
| Preview/export | pandoc, `markdown-live-preview-mode` | `C-c C-e` export, `ox-pandoc`, inline images and LaTeX |
| Outline nav | `imenu`, `markdown-outline` | `imenu`, `org-goto`, `consult-org-heading` |

General rule: keep the **visual layer shared** (font, column, colours, cursor, focus, style check, stats, chrome) and implement it as **global minor modes that hook into `text-mode-hook`**, which covers both `markdown-mode` and `org-mode`. Put format-specific glue (markup faces, list behaviour, outline) into small per-mode functions.

---

## 12. Feature checklist for the Emacs prototype

Priority **A** = core feel, **B** = strong, **C** = nice extra.

| Pri | Feature | Emacs approach |
|---|---|---|
| A | No chrome, fullscreen, no startup noise | built-ins |
| A | One writing font (Plex Mono / iA Duo if installed), larger size, line spacing | `set-face-attribute`, `line-spacing`, font fallback |
| A | Centred ~72-character column, soft wrap | window margins or `visual-fill-column`/`olivetti`, `visual-line-mode` |
| A | Soft light and dark palette, toggle key | custom faces / small theme |
| A | Blue thick cursor | `cursor` face, `cursor-type` |
| A | Dimmed (not hidden) markup, real bold/italic, same-size bold headings | mode faces |
| A | Outdented heading markers, hanging list indent | margin display / `visual-wrap-prefix-mode` / `org-indent-mode` |
| A | Focus Mode: sentence / paragraph / typewriter, one toggle | own overlays or `focus` package; recenter hook |
| A | Minimal mode line with words + reading time, selection-aware | custom `mode-line-format` |
| A | Autosave to file, remember place | `auto-save-visited-mode`, `save-place-mode` |
| B | Style Check (fillers/redundancies/clichés, strikethrough, jump to next) | font-lock word lists, extendable |
| B | Smart lists, auto-pair/wrap, curly quotes optional | markdown/org builtins, `electric-pair-mode`, `electric-quote-mode` |
| B | Outline jump (imenu) + search in one place | `imenu` + `fido-vertical-mode`/consult |
| B | Preview / export | `markdown-live-preview-mode`, pandoc; Org export |
| B | Library side panel | `dired` in a side window |
| B | Spell check (hunspell), off in code, off in Focus | `flyspell` |
| B | Responsive text size (3 steps by window width) | `window-size-change-functions` + `text-scale-set` |
| C | Parts-of-speech highlight (heuristic word lists; NLP backend optional) | font-lock / async process |
| C | Authorship: "yank as AI", dim AI text, your typing in full contrast | text properties + font-lock |
| C | Writing goal + session progress | buffer-local var in mode line |
| C | Wikilinks with create-if-missing, hashtags | `markdown-enable-wiki-links`; Org links |
| C | Name new file from first line | `write-file` helper / `before-save` prompt |
| C | Fading mode line while typing | idle timer toggling `mode-line-format` |

### Keybinding stance
Keep standard Emacs movement and editing keys untouched (C-f/b/n/p, M-a/e sentence, C-k, C-w, etc.). Put the iA-specific toggles on one free prefix such as **`C-c w`** (w = writer) — for example:
`C-c w f` focus cycle, `C-c w t` typewriter, `C-c w s` style check, `C-c w h` syntax highlight, `C-c w d` dark/light, `C-c w z` zen/fullscreen, `C-c w p` preview, `C-c w l` library, `C-c w g` goal, `C-c w o` outline jump.
Formatting stays on each major mode's own keys (`C-c C-s …` in Markdown, `C-c C-x C-f` in Org).

---

## 13. A note on respecting iA's work

iA openly asks people not to make 1:1 clones, look-alike themes, or editors that bundle their fonts. They do encourage learning from their ideas and building something of your own, and they say IBM Plex is the font to use for something similar. A **personal Emacs config** that borrows the *principles* (focus, plain text, dimmed markup, opt-in thinking tools) fits that spirit. Just don't redistribute their fonts or present it as "iA Writer for Emacs".

---

## Sources
- iA Writer product page — https://ia.net/writer
- Feature matrix — https://ia.net/writer/support/basics/features
- Settings — https://ia.net/writer/support/basics/settings
- Keyboard shortcuts (Mac) — https://ia.net/writer/support/basics/shortcuts/keyboard-shortcuts-mac
- Focus Mode — https://ia.net/writer/support/editor/focus-mode
- Syntax Highlight — https://ia.net/writer/support/editor/syntax-highlight ; *Using Parts of Speech* — https://ia.net/topics/parts-of-speech
- Style Check — https://ia.net/writer/support/editor/style-check ; *The Power of Style Check* — https://ia.net/topics/introducing-style-check
- Authorship — https://ia.net/writer/support/editor/authorship ; https://ia.net/topics/ia-writer-7 ; Markdown Annotations spec — https://github.com/iainc/Markdown-Annotations
- Smart Automation — https://ia.net/writer/support/editor/smart-automation
- Content Blocks — https://ia.net/writer/support/library/content-blocks ; Wikilinks — https://ia.net/writer/support/library/wikilinks ; Outline — https://ia.net/writer/support/library/navigate-big-documents
- Markdown guide — https://ia.net/writer/support/basics/markdown-guide
- Stats — https://ia.net/writer/support/editor/stats/stats-mac ; https://ia.net/writer/support/editor/stats/stats-windows
- Version history — https://ia.net/writer/support/help/version-history/release-notes-mac ; *Search to Navigate* (v8) — https://ia.net/topics/search-to-navigate
- Fonts: *In Search of the Perfect Writing Font* — https://ia.net/topics/in-search-of-the-perfect-writing-font ; *A Typographic Christmas* — https://ia.net/topics/a-typographic-christmas ; https://github.com/iaolo/iA-Fonts
- *Bringing Responsiveness to Apps* — https://ia.net/topics/bringing-responsiveness-the-app-world
- *Writer for iPad* (2010 launch) — https://ia.net/topics/writer-for-ipad
- *From Raw to Cooked to Sushi* — https://ia.net/topics/ia-writer-5-from-raw-to-cooked-to-sushi
- *Markdown and the Slow Fade of the Formatting Fetish* — https://ia.net/topics/markdown-and-the-slow-fade-of-the-formatting-fetish
- *Multichannel Text Processing* — https://ia.net/topics/multichannel-text-processing
- ADHD posts — https://ia.net/topics/an-adhd-friendly-writing-app ; https://ia.net/topics/after-all-everyone-is-distracted-once-in-a-while
- *Copycats and Other Monsters* — https://ia.net/topics/copycats-and-other-monsters
- Review — https://becomeawritertoday.com/ia-writer-review/
- Colours (2011 analysis) — https://data-enhanced.com/2011/06/29/ia-writers-typography-and-color-scheme/
- Emacs packages: focus (NonGNU ELPA), writegood-mode, wordsmith-mode, speech-tagger, markdown-mode, org-mode docs.
