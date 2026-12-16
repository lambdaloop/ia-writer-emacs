# Welcome to your writing room

Keep your hands on the keys and your mind in the text. This buffer is Markdown: the `#`, `*` and `_` stay visible, just quieter, and **bold** or *italic* look like what they mean. Notice that the text starts at one margin, while each heading sticks out a little to its left.

## Keys (under C-c w)

- `C-c w f` cycles focus: off → sentence → paragraph → section (this heading and everything under it)
- `C-c w t` typewriter scrolling (cursor line stays centred)
- `C-c w s` style check, then `C-c w n` / `C-c w N` to select the next / previous hit
- `C-c w h` parts of speech, `C-c w H` to choose which ones
- `C-c w p` preview, `C-c w e` export (save the file first with `C-x C-w`)
- `C-c w c` detailed stats with reading time, `C-c w g` set a word goal
- Select some text and watch the word count in the mode line follow it.

## Try the style check

Basically, at the end of the day, it is really very important to think outside the box. We should combine together our basic fundamentals and, last but not least, revert back to the drawing board in order to move the needle. The end result was, for all intents and purposes, a free gift.

## Try parts of speech

The quick brown fox jumps lazily over the sleepy dog because it is tired. Adverbs quietly creep into every sentence, and adjectives make beautiful, elegant, wonderful noise. Strong verbs carry the weight; weak verbs merely sit there. Repeat nouns consciously.

### Lists and quotes wrap to the margin

1. A numbered item that is long enough to wrap onto a second line, so you can see that the continuation lines start at the margin, not under the number.
2. Press RET at the end of an item to continue the list; press RET on an empty item to end it.
   - Nested items work too.

- [x] Research what makes writing calm
- [x] Write the plan
- [ ] Write the first draft without editing

> Writing is thinking. A quote starts at the margin like everything else, even when the line is long enough to wrap around the column.

Some `inline code`, a ==highlight==, a [link](https://example.com) and a footnote.[^1]

```python
def draft():
    return "Code blocks keep their own monospace look."
```

[^1]: Footnotes stay out of the way.
