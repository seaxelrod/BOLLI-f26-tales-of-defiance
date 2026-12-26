---
title: "README for the course book"
---

The book collects the course website's PDFs into one volume, in two
versions:

- **PDF version** (`DMC_book_pdf.tex`), for the website: front cover to
  back cover, clickable links, copied to `../DMC_book.pdf`. No links
  appendix: the links work where they are (and Preview opens only part of an
  address that wraps onto a second line in the appendix).
- **Print version** (`DMC_book_print.tex`), for Amazon KDP: no covers (KDP
  prints them from `build/DMC_book_cover.pdf`), an even number of pages, and
  the links appendix listing the web addresses for readers of paper copies.

Both use `DMC_book_body.tex` (what is in the book) and `book_style.tex`
(how it looks). The website itself is built by `../make.sh` as before; build
the website first, then the book.

# Making the book

```bash
git> . DMC_book/make_book.sh; book_all
```

| Command | Makes | From |
|---|---|---|
| `book_pieces` | `build/pieces/*.pdf`, the book's copies of the course documents and slides | their markdown, via `../make.sh` |
| `book_front` | `build/front/*.tex` | `front/*.md` (pandoc) |
| `book_print` | `build/DMC_book_print.pdf` | everything below, and the course PDFs |
| `book_cover` | `build/DMC_book_cover.pdf`, `build/front_cover.pdf`, `build/back_cover.pdf` | the print version (spine width), settings in `make_book.sh` |
| `book_pdf` | `build/DMC_book_pdf.pdf`, copied to `../DMC_book.pdf` | as `book_print`, plus the front and back covers |
| `book_counts` | pages and pieces of each kind, in the terminal | `build/*.counts` |
| `book_shrink` | a smaller `../DMC_book.pdf` | Ghostscript (`brew install ghostscript`) |
| `book_week1` | the Week 1 presentation without slide numbers, in `pieces/` | the PowerPoint decks; see below |
| `book_clean` | removes `build/`, so the next `book_all` starts from scratch | |
| `book_release` | runs `book_all`, then a new GitHub Release of `../DMC_book.pdf` (`-n`: only show what it would do) | the PDF version; needs `gh` |
| `book_downloads` | download counts of the released PDFs | GitHub, via `gh` |
| `book_all` | `book_print`, `book_cover`, `book_pdf`, `book_counts` | |

Each command skips its work when its output is newer than everything it is
made from; add `-f` to force it (`book_all -f`; `book_pieces -f` rebuilds
every copy). `book_print` and `book_pdf` run `book_pieces` and `book_front`
first, so the book never needs `make.sh` to have been run. `book_cover -g` writes
`build/DMC_book_cover_guides.pdf`, with the trim, spine, safe-area and
barcode outlines.

`book_print` reports the links copied, `#anchors` it couldn't find, and
tags to check. It runs LaTeX twice, makes the links appendix, then runs
LaTeX twice more. `book_pdf` has no appendix, so it runs LaTeX twice.

# Files

| File | What it is | Edit? |
|---|---|---|
| `DMC_book_body.tex` | the contents, in order: parts and pieces, with titles and tags | yes: the source of truth |
| `book_style.tex` | page layout, running heads, the `\book...` commands | for the look |
| `front/title.tex`, `front/copyright.tex` | title and copyright pages (LaTeX) | yes |
| `front/book_preface.md`, `front/book_intro.md`, `front/book_acknowledgements.md` | front matter texts (markdown) | yes |
| `front/pages_and_pieces.tex` | the Pages and Pieces page | the intro text |
| `front/ai_assistance.tex` | the AI Assistance page; its tables are made by `exec/book_examine.py --tex` during the build | the intro text |
| `make_book.sh` | the commands; settings for the cover, tag check and site links | the settings at the top |
| `exec/book_links.py` | copies the course PDFs' links onto the book's pages | |
| `exec/book_links_appendix.py` | writes the web links appendix | |
| `exec/book_cover.py` | writes the KDP cover and the covers for the PDF version | |
| `exec/book_pptx_nonumbers.py` | copies a PowerPoint deck without slide numbers or slide references | |
| `pieces/` | pieces made by hand for the book (the Week 1 presentation) | no: remade with `book_week1` |
| `DMC_book_pdf.tex`, `DMC_book_print.tex` | set the version switches, then read the rest | rarely |
| `build/` | everything made (not in git) | no |

In the front matter texts, start headings at `##` (they are not listed in
the contents), and write links as from the site's root folder, as on the
website. Links to pieces in the book become links inside the book. A
`front/NAME.tex` you write yourself is used in place of `front/NAME.md`.

# DMC_book_body.tex

```latex
\bookpart[Week 1]{Week 1: \emph{Notes from Underground}, Human Outlier Analysis}
\bookpiece{core}{../DMC_week1}{DMC course: Week 1}
\bookslides{../mind_control_1/DMC_Week1_NotesFromUnderground_merge}{DMC Week 1 Presentation}
\bookpiece{optional}{../mind_control_3/simulation_rogan_musk}{Base Reality Is Probably Boring}
\bookpiece[recto,head={Short Head}]{extra}{../path/file}{A Long Title}
```

- `\bookpart[Running head]{Contents title}`: a part, starting on a
  right-hand page. The short form goes in the left-hand running heads.
- `\bookpiece[options]{tag}{path}{Title}`: a course PDF, path from this
  folder without `.pdf`. Tags: `core`, `optional`, `class`, `extra`,
  `reference`.
  Options: `recto` (start on a right-hand page), `fit` (shrink to the
  margins, as for slides), `head={...}` (a shorter right-hand running head),
  `site={path}` (the course-site file a copy in `pieces/` stands for, so
  links to the site file go to this piece).
- `\bookslides{path}{Title}`: a class presentation (shrunk to the margins,
  counted as a presentation).
- `\bookfront{name}{Title}`: a front matter text, on a right-hand page.

Titles are LaTeX: `\emph{...}`, `\&`, ``` ``...'' ```.

Running heads: the page number at the outer corner; the part's short title
on left-hand pages, the piece's title on right-hand pages. Blank pages (for
right-hand starts) have no head and are counted on the Pages and Pieces
page.

# The book's copies of the course pieces

`book_pieces` builds a copy of every course document and slide deck in the
book from its markdown, into `build/pieces/` (same paths as on the site). It
runs the website's own build (`_git_build_latex` in `../make.sh`, so the
same filters, `header.tex` and fonts), with four changes, set through the
`DMC_PDF_*` variables `make.sh` reads:

- no page numbers (`exec/book_piece_header.tex`; for slides, the metropolis
  frame number is turned off): the book puts its own at the bottom of every
  page;
- no table of contents, even if the YAML header asks for one
  (`exec/book-notoc.lua`), since its page numbers would be the piece's own;
- the book's text width (`bookPieceGeometry` in `make_book.sh`): 6.75 in,
  centered; the book moves each page 0.125 in toward the outer edge, so the
  spine-side margin is 1 in and the outer one 0.75 in. Slides are still
  shrunk to the margins;
- written to `build/pieces/`, not next to the markdown.

`make.sh` must have these settings in `_git_build_latex` (look for
`DMC_PDF_OUT`); without them `book_pieces` stops with a message, because
`make.sh` would only check the site's own PDFs and build nothing.

`\bookpiece` uses the copy when there is one; links to the site file go to
it. Pieces with no markdown in `filesToMake` or `filesForBeamer` keep the
site's PDF. Contents lists written by hand in the markdown, and agenda
slides with slide numbers, are not changed.

# The Week 1 presentation

The other presentations are built from markdown. Week 1 was made in
PowerPoint, so its book version, without slide numbers, takes a few steps
by hand. Redo them whenever the decks change (`book_week1` says what is
out of date).

The site version (`mind_control_1/DMC_Week1_NotesFromUnderground_merge.pdf`)
merges two PDF exports: the deck without popups, with slides 3 and 12 from
the deck with popups added after their plain versions:

```bash
pdftk A=DMC_Week1_NotesFromUnderground_without_popups.pdf \
      B=DMC_Week1_NotesFromUnderground.pdf \
      cat A1-3 B3 A4-12 B12 A13-end output DMC_Week1_NotesFromUnderground_merge.pdf
```

For the book:

1. Once: install python-pptx in the site's `.venv`
   (`.venv/bin/pip install python-pptx`). `pdftk` must be on your path.
2. `book_week1` copies each deck in `bookWeek1Decks` (in `make_book.sh`)
   to `pieces/<deck>_book.pptx`, without the slide number boxes and without
   the "Slides 3-4, PDF 3-5" column on the agenda slide (slide 2).
3. Open each `_book.pptx` copy in PowerPoint and save it as PDF in
   `pieces/`, with the same name. Choose **Best for electronic distribution
   and access**: "Best for printing" drops the YouTube clip links. Use the
   same choice for both decks.
4. `book_week1` again merges the two PDFs, with the page list in
   `bookWeek1Pages`, into `pieces/DMC_Week1_NotesFromUnderground_merge.pdf`.
5. `DMC_book_body.tex` uses it, and names the site file it stands for, so
   links to the presentation on the site go to it inside the book:
   `\bookslides[site={../mind_control_1/DMC_Week1_NotesFromUnderground_merge}]{pieces/DMC_Week1_NotesFromUnderground_merge}{DMC Week 1 Presentation}`
6. `book_all`.

In git: the two exported PDFs and the merged PDF are kept (the scripts
can't remake them without PowerPoint); the `_book.pptx` copies are ignored.

# The tags

- *core*: assigned, or one of the course's own pages (homework pages,
  welcome letter, syllabus, preface). Unmarked in the contents.
- *optional*: stated as optional in the homework.
- *class*: mentioned in class.
- *extra*: on the website only (reachable through the references pages).
- *reference*: a references page, for the course overall or for one week:
  the pages the core references page (`materials/DMC_references_and_info`)
  links to.

The contents labels each piece with its tag, in that standard order
(optional, class, extra, reference), and the Pages and Pieces table counts
each tag. `book_print` warns when a tag doesn't match the links: a
*reference* piece the core references page doesn't link to, or the reverse,
and an *extra* piece that an assigned, presentation or optional piece links
to (it may belong in *class*).
Pieces you have settled by hand go in `bookTagChecked` in `make_book.sh`.

# Checking a new build

- Same pieces, in the same order, as the old root `make_book.sh` built.
- The link counts are near the old ones (1247 links, 237 internal, 633 in
  the appendix); the front matter's own links add a few.
- Right-hand starts: the contents, each front matter text, page 1, each
  week, the links appendix.
- `book_counts`: the rows add up to the total.

# The PDF version on the web

The PDF version is not committed to the course repository (it is about 64
MB, and every committed version would stay in the history). It is published
as a GitHub Release of `bookReleaseRepo` (the course repository) with
`book_release`, always as `DMC_book.pdf`, so

    https://github.com/seaxelrod/BOLLI-f26-tales-of-defiance/releases/latest/download/DMC_book.pdf

is always the newest. The address to give people is
**crossthinkingpress.com/dmc-book/**, a small redirect page
(`dmc-book/index.html`) in the `seaxelrod.github.io` repository that
forwards to that link. GitHub counts each download; `book_downloads` shows
the counts. Release files are downloaded rather than shown in the browser.

To keep a record of the counts over time: `. DMC_book/book_extras.sh;
book_downloads_log` appends a timestamped line with the newest release's
count to `book_downloads.log`. Commands that don't build anything go in
`book_extras.sh`, because any change to `make_book.sh` rebuilds every piece.
