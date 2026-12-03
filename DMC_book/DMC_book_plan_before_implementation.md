---
title: "Plan for Restructuring the Course Book"
subtitle: "Step 1 (Plan A): DMC_book/ folder, LaTeX master, hand-editable front matter"
date: "Dec 2, 2026"
author: "Scott, assisted by Claude Anthropicson"
---

## Goals

- The final pass is understandable and reproducible: how the book looks is in
  LaTeX files you can read and edit, not in the logic of a shell script.
- `DMC_book_body.tex` is the source of truth for what is in the book and in
  what order. It replaces the `bookFiles` list in `make_book.sh`.
- Title page, copyright page, preface, introduction, and acknowledgements are
  ordinary files you edit by hand.
- `make.sh` builds only the website. Everything for the book lives in
  `DMC_book/` and is built by the book's own script, in separate steps that
  each skip work that is already up to date.
- Same conventions as now: standard order, and right-hand starts for the
  title page, contents, preface, introduction, acknowledgements, the start of
  the main text, each week, and the appendix.

This is Step 1. Step 2 (book versions of the course PDFs, for a consistent
look) and a possible Path B (all pieces as LaTeX) come later and build on it.

## Decisions so far

- Document class: **memoir**, as in the 2022 book.
- Two versions, as now: **PDF** (for the website, clickable links) and
  **print** (for KDP). Both use the same layout, including the blank pages for
  right-hand starts, so they differ only where marked with `\onlyInPdf` /
  `\onlyInPrint`.
- The PDF version includes the back cover, so its readers see what print
  readers see.
- The links appendix stays in both versions.
- GitHub Releases: later, if ever. First, an optional step to shrink the
  website PDF.

## Folder layout

```
git/
  make.sh                       website only
  DMC_book/
    make_book.sh                the book's script (moved here)
    README_book.md              how to build the book
    .gitignore                  keeps build/ and big outputs out of git

    DMC_book_pdf.tex            wrapper: PDF version switches, then \input body
    DMC_book_print.tex          wrapper: print version switches, then \input body
    book_style.tex              memoir layout, page styles, running heads,
                                  and the book's commands (below)
    DMC_book_body.tex           THE BOOK: front matter, parts, pieces, in order

    front/
      title.tex                 title page (hand-edited LaTeX)
      copyright.tex             copyright page (hand-edited LaTeX)
      book_preface.md           your journey (you draft)
      book_intro.md             the introduction, with unnumbered subsections
                                  that stay out of the contents (you draft)
      book_acknowledgements.md  (moved from the main folder)
      pages_and_pieces.tex      the Pages and Pieces table (LaTeX)

    exec/
      book_links.py             copies links onto included pages (moved out of
                                  the shell script into its own file)
      book_links_appendix.py    writes the web links appendix
      book_cover.py             KDP cover, and the back cover for the PDF

    build/                      everything generated; not in git
      front/                    preface, intro, acknowledgements as LaTeX
      pieces/                   Step 2: book versions of the course PDFs
      work/                     LaTeX work files (see note on Dropbox below)
      DMC_book_print.pdf        for KDP
      DMC_book_cover.pdf        for KDP
    DMC_book.pdf                the website's copy, committed when published
```

Paths to course pieces in `DMC_book_body.tex` are relative to the main
folder's files (for example `../mind_control_3/week3_presentation`), so the
book always uses the current course PDFs.

## Who edits what

| File | Edited by | Notes |
|---|---|---|
| `DMC_book_body.tex` | you | order, parts, pieces, tags, titles in the contents |
| `book_style.tex` | you, or me on request | the look of the whole book |
| `DMC_book_pdf.tex`, `DMC_book_print.tex` | rarely | version switches only |
| `front/title.tex`, `front/copyright.tex` | you | plain LaTeX |
| `front/*.md` | you | converted to LaTeX by the script |
| `make_book.sh`, `exec/*.py` | me | the machinery; you shouldn't need to read it |
| `build/` | nobody | always regenerated |

## What `DMC_book_body.tex` will look like

```latex
\frontmatter
\input{front/title}
\input{front/copyright}
\booktableofcontents
\bookfront{preface}{Preface}
\bookfront{intro}{Introduction}
\input{front/pages_and_pieces}
\bookfront{acknowledgements}{Acknowledgements}

\mainmatter
\bookpart{Front Matter}
\bookpiece[recto]{core}{../DMC_welcome}{Welcome Letter}
\bookpiece{core}{../DMC_syllabus}{Syllabus}
\bookpiece[recto]{core}{../DMC_preface}{Course Preface}
\bookpiece{extra}{../mind_control_extras/DMC_Chronology}{DMC Chronology}
...
\bookpart{Week 3: \emph{The Matrix}, Analysis of Societal Control}
\bookpiece{core}{../DMC_week3}{DMC Course: Week 3}
\bookslides{../mind_control_3/week3_presentation}{DMC Week 3 Presentation}
\bookpiece{optional}{../mind_control_3/the_matrix_and_the_rest_of_us}{No One Is Coming}
...
\backmatter
\booklinksappendix
\onlyInPdf{\bookbackcover}
```

The commands, defined in `book_style.tex`:

- `\bookpart{title}`: starts a part on a right-hand page; a contents entry
  and a bookmark.
- `\bookpiece[options]{tag}{file}{title}`: includes a course PDF. The tag
  (`core`, `optional`, `referenced`, `extra`) sets the gray label in the
  contents and the category in the Pages and Pieces table. Options:
  `recto` (start on a right-hand page), `fit` (shrink to the margins, as for
  slides).
- `\bookslides{file}{title}`: a presentation; same as `\bookpiece` with
  `fit` and the presentation category.
- `\bookfront{name}{title}`: one of your own front-matter texts, from
  `build/front/name.tex`; starts on a right-hand page.
- `\booklinksappendix`, `\bookbackcover`: the appendix and the back cover.

LaTeX itself will do what the shell script does now:

- right-hand starts (memoir's `\cleartorecto`, with blank pages unnumbered
  and counted)
- page numbers on the outside corners, and running heads (for example, the
  part on left-hand pages and the piece on right-hand pages)
- contents entries, bookmarks, and the tag labels and key
- the Pages and Pieces counts: LaTeX counts each piece's pages as it
  includes it, by category, and fills in the table on its second pass
- an even page count in print

The two Python steps that stay, as separate files: copying links onto the
included pages (pdfpages can't), and writing the links appendix. The tag
check moves into `book_links.py` and reads the tags from
`DMC_book_body.tex`.

## The script's steps

Each is a separate command in `DMC_book/make_book.sh`, run from `DMC_book/`,
and each skips work that is already up to date.

| Command | Does | Rebuilds when |
|---|---|---|
| `book_init_body` | one time only: writes the first `DMC_book_body.tex` from the current `bookFiles`, with titles from each piece's YAML | never runs again unless asked; won't overwrite |
| `book_front` | converts `front/*.md` to `build/front/*.tex` | a `.md` changed |
| `book_pdf` | builds `DMC_book.pdf`: LaTeX, links, appendix, LaTeX, links | any input newer than the output |
| `book_print` | builds `build/DMC_book_print.pdf` the same way | same |
| `book_cover` | builds `build/DMC_book_cover.pdf` and the back cover for the PDF version | the print PDF changed |
| `book_counts` | prints the Pages and Pieces table in the terminal | always (fast) |
| `book_shrink` | optional: smaller website PDF (Ghostscript) | the PDF changed |
| `book_all` | all of the above, in order | |

Build order: `book_front`, then `book_print`, then `book_cover`, then
`book_pdf` (the PDF version includes the back cover, so it comes after the
cover).

LaTeX's work files stay in a temporary folder outside Dropbox during a build,
as now, because rewriting them quickly in Dropbox caused the cut-off `.aux`
errors. Only finished files are copied into `DMC_book/`.

## Taking the book out of `make.sh`

You're right that it is essentially two lines: remove `book_foreword` and
`book_acknowledgements` from `filesToMake`. Along with that:

- Move `book_acknowledgements.md` into `DMC_book/front/`. `book_foreword.md`
  is replaced by `book_preface.md` and `book_intro.md`, which start in
  `DMC_book/front/`. Delete the old `book_foreword.*` and
  `book_acknowledgements.*` files from the main folder (their `.html` and
  `.pdf` too), so the website has no leftovers.
- Update the line in `README.md` that says the website build includes the
  hidden `book_acknowledgments` and `book_foreword`.
- Keep `filters/pdf-anchors.lua` in `make.sh`. The book depends on it: it
  gives the course PDFs the anchors that links inside the book jump to.
- The book reads the course PDFs but never writes to the main folder, except
  `DMC_book/`. So the website build never needs to know about the book, and
  the book is built after the website, as now.

## `.gitignore` in `DMC_book/`

```
build/
*.log
*.aux
*.toc
*.out
```

`DMC_book.pdf` is committed only when you publish a new version.

## Order of work

1. Create `DMC_book/` with the wrappers, `book_style.tex`, `front/title.tex`
   and `front/copyright.tex` (from what the script makes now), and move the
   scripts and `book_acknowledgements.md` in.
2. Run `book_init_body` to write `DMC_book_body.tex` from the current list.
3. Build both versions and compare them with the current ones: same pieces,
   same order, same links count (1247), same appendix (633 links), right-hand
   starts in the same places. This is the check that nothing was lost.
4. Switch over: take the book out of `make.sh`, update `README.md` and the
   link in `index.html`, add `.gitignore`, delete the old main-folder book
   files.
5. Add your preface and introduction drafts in place of the foreword.

The old `make_book.sh` stays untouched until step 3 passes, so you can build
the current book at any time during the switch.

## Questions before I start

1. Should the PDF version also start with the front cover, or only end with
   the back cover?
2. Running heads: the part (week) on left-hand pages and the piece title on
   right-hand pages, like the 2022 book? Or something else?
3. Where should the website's copy live: `DMC_book/DMC_book.pdf` (and I
   change the link in `index.html`), or keep a copy at `git/DMC_book.pdf` so
   the current link keeps working?
4. Step 1 still uses the website's course PDFs, with their own page numbers
   at the bottom. Running heads and book page numbers at the top will sit
   above them until Step 2 makes book versions without page numbers. Is that
   acceptable for now?
