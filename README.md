iA Writer Mode
==============

A calm, focused Emacs minor mode for writing prose in Markdown and Org.

![ia-writer-mode in a Markdown buffer, with style check on](screenshots/markdown.png)

![ia-writer-mode in an Org buffer, with section focus on the "Plan" heading](screenshots/org.png)


Features
--------

 - One centred column of text, `ia-writer-line-length` characters wide (72
   by default) or a fraction of the window (a float between 0.0 and 1.0),
   with soft wrap. Fringes stay at the window edges, and the text stays
   centred even when line numbers are on.
 - Interactively change the column width with:  
   `ia-writer-decrease-width C-c { { { ...`  
   `ia-writer-increase-width C-c } } } ...`  
   `ia-writer-adjust-width C-c w =` (by the prefix argument, or reset)
 - Markup stays visible but dimmed. Headings are bold at text size and stick
   out a little to the left of the text (`ia-writer-heading-outdent`), while
   paragraphs, list items and quotes start flush at the margin, wrapped lines
   included. Completed tasks fade.
 - **Focus** (`C-c w f`) cycles off → sentence → paragraph → section and
   dims everything else. A section is the current heading and all the text
   under it, subheadings included, up to the next heading of the same or a
   higher level (`**` in Org, `##` in Markdown, at any depth). `C-c w F`
   picks a scope directly, and `ia-writer-focus-scopes` sets what `C-c w f`
   cycles through. Spell checking pauses while focus is on.
 - **Typewriter scrolling** (`C-c w t`) keeps the cursor line centred.
 - **Style check** (`C-c w s`) strikes through fillers, redundancies and
   clichés. `C-c w n` / `C-c w N` select the next or previous hit so `C-w`
   removes it. Nothing is ever deleted for you.
 - **Parts of speech** (`C-c w h`, pick classes with `C-c w H`) colours
   adjectives, nouns, adverbs, verbs and conjunctions, using spaCy through
   the bundled `ia-pos.py` (run with `uv`), or built-in word lists as a
   fallback.
 - A minimal mode line with the buffer name and word count (of the selection,
   when there is one) that fades while you type. `C-c w m` brings back your
   usual mode line.
 - Detailed stats with reading time (`C-c w c`), a word goal (`C-c w g`),
   preview in eww (`C-c w p`) and export (`C-c w e`).
 - Smart RET continues Markdown and Org lists and quotes, and ends them on an
   empty item. Otherwise RET does whatever it normally does.
 - Turns off `display-line-numbers-mode`, `hl-line-mode` and
   `org-indent-mode` in writer buffers, and restores them afterwards.

ia-writer-mode doesn't touch your font, cursor or theme. Its colours are
derived from the current theme and applied with buffer-local face remapping,
and they update when you switch themes. Everything it does is buffer-local,
so you can write prose in one window and code in another, side-by-side in the
same frame.


Requirements
------------

 - Emacs 30.1
 - [markdown-mode](https://github.com/jrblevin/markdown-mode) (optional,
   for Markdown buffers)
 - [uv](https://docs.astral.sh/uv/) (optional, for spaCy parts of speech)


Installation
------------

Clone the repository:

    git clone https://github.com/lambdaloop/ia-writer-emacs.git

and add to your `init.el` file:

    (use-package ia-writer
      :load-path "~/path/to/ia-writer-emacs"
      :config (global-ia-writer-mode 1))

`global-ia-writer-mode` turns the mode on in every buffer whose major mode is
in `ia-writer-major-modes` (Markdown and Org by default). To enable it per
mode instead:

    (add-hook 'org-mode-hook #'ia-writer-mode 90)

With Emacs 30 you can also install straight from GitHub:

    (use-package ia-writer
      :vc (:url "https://github.com/lambdaloop/ia-writer-emacs")
      :config (global-ia-writer-mode 1))


Doom Emacs
----------

In `packages.el`:

    (package! ia-writer
      :recipe (:host github :repo "lambdaloop/ia-writer-emacs"
               :files ("*.el" "ia-pos.py")))

In `config.el`:

    (use-package! ia-writer
      :demand t
      :config
      (setq ia-writer-line-length 80)
      (global-ia-writer-mode 1))

    (map! :leader (:prefix-map ("t" . "toggle") "v" #'ia-writer-mode))

Then run `doom sync`. If you're coming from olivetti, remove its hooks and
`(package! olivetti)`. ia-writer-mode turns `org-indent-mode` off by itself,
so `org-startup-indented` can stay.

The command map lives on `C-c w` inside writer buffers, which shadows Doom's
`C-c w` there. To use another prefix, set it before the package loads (in an
`:init` block):

    (setq ia-writer-keymap-prefix "C-c W")   ; or nil, and bind it yourself:
    (map! :map ia-writer-mode-map "C-c W" #'ia-writer-command-map)


Parts of Speech
---------------

The first `C-c w h` runs `uv run --script ia-pos.py`, which downloads spaCy
and `en_core_web_sm` (about 50 MB) into the uv cache. After that it starts in
a second or two. Without `uv`, or with
`(setq ia-writer-pos-backend 'heuristic)`, built-in word lists are used
instead.


Options
-------

| Variable | Default | |
|---|---|---|
| `ia-writer-line-length` | 72 | column width (chars, or 0–1 fraction of the window) |
| `ia-writer-major-modes` / `-exceptions` | markdown, org / nil | where `global-ia-writer-mode` turns on |
| `ia-writer-local-effects` | nil | functions or minor modes called with 1 / -1, e.g. `mixed-pitch-mode` |
| `ia-writer-mode-enable-hook` / `-disable-hook` | nil | run on enable / disable |
| `ia-writer-fringes-outside-margins` | t | fringes at the window edges |
| `ia-writer-heading-outdent` | 2 | columns headings stick out to the left (0 = flush) |
| `ia-writer-line-spacing` | nil | e.g. 0.4 for airy iA-like lines |
| `ia-writer-flat-headings` | t | headings at text size, default colour |
| `ia-writer-mode-line` / `ia-writer-fade-mode-line` | t / t | minimal mode line, fading |
| `ia-writer-disable-modes` | line numbers, hl-line, org-indent | turned off in writer buffers |
| `ia-writer-focus-scopes` | sentence, paragraph, section | what `C-c w f` cycles through |
| `ia-writer-focus-pause-modes` | flyspell, spell-fu, jinx | paused during focus |
| `ia-writer-smart-return` | t | list-continuing RET |
| `ia-writer-style-custom-patterns` / `-exceptions` | nil | your own style rules |
| `ia-writer-pos-backend` | auto | `spacy`, `heuristic` |

Try it on `demo.md` or `demo.org`. See `writer-features.md` for the design
notes behind each feature.


Bugs and Feature Requests
-------------------------

Use GitHub issues. For bugs, please make sure you can reproduce with:

    $ emacs -Q -l ia-writer.el


Inspiration
-----------

ia-writer-mode is inspired by [iA Writer](https://ia.net/writer), whose
ideas about focus, dimmed markup, syntax highlighting for prose and a quiet
interface it borrows freely. It is not affiliated with or endorsed by
Information Architects.

The centring and width commands are modelled on rnkn's
[Olivetti](https://github.com/rnkn/olivetti), and the packaging (a global
mode with local effects) follows
[Writeroom Mode](https://github.com/joostkremers/writeroom-mode). If you only
want a centred column, Olivetti is smaller and does that beautifully.


License
-------

ia-writer-mode is free software, released under the
[GNU General Public License v3](LICENSE) or later.
