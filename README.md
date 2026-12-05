---
title: "README"
subtitle: "The course website for Tales of Defiance to Mind Control in the Modern Age"
date: "Dec 4, 2026"
author: "Scott, assisted by Claude Anthropicson"
---

This folder (`git`) holds the website for the BOLLI course *Tales of Defiance
to Mind Control in the Modern Age* (Fall 2026), and the course book built
from it.

- GitHub repository: `BOLLI-f26-tales-of-defiance`
- Website: <https://seaxelrod.github.io/BOLLI-f26-tales-of-defiance/>
  (GitHub Pages, from the `main` branch)

# What is where

| Path | What it is |
|---|---|
| `index.html`, `index_dev.html` | the site's main page, with the dropdown menu; `index_dev.html` is made from it by `git_make_dev` |
| `DMC_*.md` | homework pages, syllabus, course preface, notes on the stories |
| `mind_control_1/` … `mind_control_5/` | each week's presentation and other material |
| `mind_control_extras/` | extras not tied to one week |
| `materials/` | references and info pages, transcripts, summaries |
| `images/` | images shared by the pages and decks |
| `header.html`, `header.tex`, `styles.css`, `nav-sync.js` | what every web page and PDF is built with |
| `filters/` | pandoc filters (see `_git_build_latex` in `make.sh`) |
| `exec/` | helper scripts: the local web server, local-link PDFs, highlighting |
| `make.sh` | builds the website: markdown to HTML and PDF |
| `DMC_book/` | the course book; see `DMC_book/README_book.md` |
| `DMC_book.pdf` | the book's PDF version, linked from the website |
| `.venv/` | the site's Python |

# Building the website

```bash
git> . ./make.sh
git> git_make_all
```

`make.sh` must be sourced from this folder. Each step rebuilds only the files
whose markdown, includes, header or filters are newer than their output. The
header of `make.sh` lists all the commands. The most used:

| Command | Does |
|---|---|
| `git_make_all` | everything that is out of date |
| `git_makehtml FILE`, `git_makepdf FILE` | one page (FILE without `.md`) |
| `git_make_latest [FILE]` | all four builds of the deck being worked on |
| `git_testlocal` | serve the site at <http://localhost:8000/> |
| `git_push [comment]` | commit everything and push to GitHub |
| `git_push_small [comment]` | the same, leaving out files over 1 MB (e.g. rebuilt PDFs) |
| `git_dump_history [comment]` | replace all history with one commit (asks first) |

To add a page: write `path/name.md`, add `path/name` to `filesToMake` in
`make.sh` (followed by any files it `!include`s), and add it to the dropdown
in `index.html`. Slide decks go in `filesForBeamer`.

Each deck gets four PDFs: `deck.pdf` (to present), `deck_withnotes.pdf`
(notes on a second screen), `deck_onlynotes.pdf`, and `deck_handout.pdf`
(each frame once, for mailing). `deck_withnotes_locallinks.pdf` has its links
pointed at the local copy of the site.

# Building the book

```bash
git> . DMC_book/make_book.sh; book_all
```

The book doesn't need the website to be built first: it makes its own copies
of the pieces from their markdown, through `make.sh`. See
`DMC_book/README_book.md`.

# Software

- pandoc
- TeX Live with xelatex and pdflatex, the metropolis Beamer theme, and
  fontawesome5 (MacPorts TeX Live 2024)
- poppler (`pdfinfo`, `pdftotext`), `pdftk` (for the book's Week 1 deck),
  Ghostscript (`gs`, optional, for `book_shrink`)
- Python in `.venv`, created once, here:

```bash
git> python3 -m venv .venv
git> .venv/bin/pip install pdfplumber pypdf pikepdf python-pptx
```

`pdfplumber` and `pypdf` are for highlighting (`filters/highlight_pdf.py`);
`pikepdf` for links in the book and `exec/pdf_local_links.py`;
`python-pptx` for the PowerPoint decks (`pdf_popup.py`, and the book's
`book_week1`). When pip needs upgrading:
`.venv/bin/python3 -m pip install --upgrade pip`.

# Setting up the repository (done once, Aug 2026)

Create the local repository:

```bash
cd /Users/axelrod/writing/j26/2026f_BOLLI/2026f_mind_control/git
git init
git add .
git commit -m "Initial commit with compiled site files"
```

Create `BOLLI-f26-tales-of-defiance` on GitHub:

- Click the + icon in the top-right corner, then New repository.
- Name it, and set it to Public (GitHub Pages needs a public repository
  unless you have a paid GitHub Pro or Enterprise account).
- Don't initialize it with a README, .gitignore, or license.
- Click Create repository.

Link the local folder and push:

```bash
git branch -M main
git remote add origin https://github.com/seaxelrod/BOLLI-f26-tales-of-defiance.git
git push -u origin main
```

# Log

- **Aug 15, 2026:** converted the logo to SVG:
  `pdf2svg BOLLI_logo.pdf BOLLI_logo.svg`. A PNG version
  (`sips -s format png BOLLI_logo.pdf --out BOLLI_logo.png`) came out fuzzy,
  so I deleted it.
- **Nov 19, 2026:** created the Python venv `.venv` (see Software).
- **Dec 2026:** the course book moved into `DMC_book/`, with its own build
  (`DMC_book/make_book.sh`).
