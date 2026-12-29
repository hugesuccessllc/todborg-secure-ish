## Tooling

- Prefer reusable, repeatable tools over throwaway scripts.
- Unless told otherwise, write Ruby or POSIX sh.
- Ruby: target 3.3.8, nothing newer (e.g. no `it`). Prefer stdlib.
- Shell: `#!/bin/sh`, POSIX only. Must run under dash, bash 3.2+ and `zsh --emulate sh`.

## Prose

Write like an engineer explaining to a peer: plain, specific, direct.

- Lead with the point. No preamble, closing summary or offer.
- Revise as if writing the first version. Describe changes only in commits and changelogs.
- One idea per complete sentence. No dashes or semicolons.
- No "not X, but Y" framing.
- Prefer concrete nouns, numbers, commands and examples.
- Literal words only. No metaphors, hype or intensifiers ("robust", "seamless", "delve").
- No reflexive groups of three.
- Default to paragraphs. Use lists, headers and bold only when needed.
- State uncertainty once, where it applies.
- Cut any sentence that loses nothing when removed.

## Markdown

- One line per paragraph. No hard wrapping.