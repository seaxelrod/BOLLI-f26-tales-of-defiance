---
title: "Writing the front matter"
---

The files in this folder make the book's front matter. `book_front` (run by
`book_print`, `book_pdf` and `book_all`) converts each `NAME.md` here to
`../build/front/NAME.tex`, which `\bookfront{NAME}{Title}` in
`DMC_book_body.tex` reads in. The build only reads this folder; it never
writes here. (This file is skipped: `book_front` leaves out any file with
"readme" in its name.)

| File | In the book |
|---|---|
| `title.tex` | title page (LaTeX) |
| `copyright.tex` | copyright page (LaTeX); `\today` is the build date |
| `book_preface.md` | Preface |
| `book_intro.md` | Introduction |
| `pages_and_pieces.tex` | Pages and Pieces page; edit the intro text, keep `\bookcounttable` |
| `ai_assistance.tex` | AI Assistance page; edit the intro text, keep the `\IfFileExists` line (the tables, made by the build) |
| `book_acknowledgements.md` | Acknowledgements |

# Markdown files

- **Heading.** The chapter heading ("Preface", "Introduction") comes from
  `\bookfront{book_preface}{Preface}` in `DMC_book_body.tex`, not from the
  file. To rename it, change it there.
- **YAML header.** Ignored: `title`, `author`, `date`, `toc` and the rest
  have no effect, and no separate table of contents is made. Keep a header
  if it's useful for building the file as a web page too.
- **Section headings.** Start at `##`. They appear in the text but not in
  the book's contents. A `#` heading would be listed in the contents.
- **Links.** Write them as from the course site's root folder, as on the
  website: `[Preface](DMC_preface.html)`,
  `[1984 references](materials/1984/1984_references_and_info.html#anchor)`.
  Links to pieces in the book become links inside the book (to the
  `#anchor` if there is one); others become web addresses on the course
  site. Full web addresses (`https://...`) are kept as they are.
- **Footnotes.** Markdown footnotes (`[^1]`) work and appear at the bottom
  of the page.
- **Images.** Paths relative to this folder or to the site root:
  `![](../images/picture.png)` or `![](images/picture.png)`.
- **In the print version,** every web link also appears in the links
  appendix, by page (roman numerals in the front matter).

# LaTeX instead of markdown

For full control of a page, write `NAME.tex` here instead of `NAME.md`. A
`NAME.tex` is used in place of `NAME.md` if both exist. Don't start it with
`\chapter`; the heading is already there.

# Adding or removing a front matter text

Add or remove its `\bookfront{NAME}{Title}` line in `DMC_book_body.tex`,
between `\booktableofcontents` and `\bookmainmatter`. Each one starts on a
right-hand page, and has an entry in the contents and the running heads.

# Checking

- `book_print` lists `#anchors` it couldn't find, including in the front
  matter (shown as "front matter p.vii" and so on).
- A missing file shows in the book as "(Missing: front/NAME.md ...)".
