#!/bin/bash
# Build the course book. Source this file, then run a command:
#
#     . DMC_book/make_book.sh       (from the git folder, or from anywhere)
#     book_all                      everything that is out of date
#
# Commands (each skips its work if its output is newer than everything it is
# made from; add -f to force it):
#     book_pieces   the book's copies of the course documents and slides,
#                   build/pieces/*.pdf: no page numbers, no tables of
#                   contents, the book's text width (pandoc, via ../make.sh)
#     book_front    front/*.md -> build/front/*.tex (pandoc)
#     book_print    the print version, build/DMC_book_print.pdf (for KDP)
#     book_cover    the KDP cover, build/DMC_book_cover.pdf, sized from the
#                   print version's page count; also the trimmed front and
#                   back covers for the PDF version. -g: with guide lines
#     book_pdf      the PDF version, with covers and clickable links (and no
#                   links appendix), copied to the course site as
#                   ../DMC_book.pdf
#     book_counts   pages and pieces of each kind, in the terminal
#     book_shrink   make ../DMC_book.pdf smaller (needs Ghostscript)
#     book_week1    the Week 1 PowerPoint presentation without slide numbers
#                   (run it, save the copies as PDF in PowerPoint, run again)
#     book_clean    remove build/ (everything made), to build from scratch
#     book_release  book_all, then publish ../DMC_book.pdf as a new GitHub
#                   Release (the address crossthinkingpress.com/dmc-book/
#                   always gives the newest); -n: only show what it would
#                   do. Needs gh
#     book_downloads  download counts of the released PDFs (needs gh)
#     book_all      book_print, book_cover, book_pdf, book_counts (book_print
#                   runs book_pieces and book_front first)
#
# What is in the book, and in what order: DMC_book_body.tex. The look:
# book_style.tex. Title and copyright pages: front/title.tex and
# front/copyright.tex. Preface, introduction, acknowledgements:
# front/*.md. See README_book.md.
#
# Needs pdflatex (memoir, pdfpages, zref, hyperref), pandoc, pdfinfo and
# pdftotext (poppler), and Python with pikepdf, from ../.venv.

# The folder this file is in (DMC_book), whatever folder it is sourced from
_bk_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

#############################################################################
# Settings

# Web addresses of the course site, and the site's folder (relative to
# DMC_book). Links in the course PDFs to site pages that are in the book
# become links inside the book.
bookSiteUrls='https://seaxelrod.github.io/BOLLI-f26-tales-of-defiance/ http://localhost:8000/'
bookSiteRoot='..'

# GitHub Releases of the PDF version (book_release, book_downloads): the
# course site's repository. The file is always attached as DMC_book.pdf, so
#   https://github.com/<repo>/releases/latest/download/DMC_book.pdf
# is the newest one; crossthinkingpress.com/dmc-book/ (a redirect page in
# the seaxelrod.github.io repository) points there.
bookReleaseRepo='seaxelrod/BOLLI-f26-tales-of-defiance'

# For the tag check (book_print): the core references page (relative to the
# site root, without extension), and pieces whose tags you have settled by
# hand, so they are not reported. The tags, in their standard order:
#   optional   stated as optional in the homework
#   class      mentioned in class (can't be checked from links)
#   extra      on the website only; warned about if a core, presentation
#              or optional piece links to it (a sign it came up in class)
#   reference  a references page: exactly the pieces the core references
#              page links to
bookCoreReferences='materials/DMC_references_and_info'
bookTagChecked=(
  mind_control_4/Claude_compact_notes_midDraft8
)

# Shrunk pieces (\bookslides, \bookpiece[fit]): width and shift toward the
# outer edge, in inches. Must match \bookfitwidth and \bookfitoffset in
# book_style.tex.
bookFitWidth=7.375
bookFitOffset=0.1875

# The book's copies of the course documents (book_pieces): page layout, as
# pandoc geometry. The text is 6.75 in wide, the book's text width; the book
# moves each page bookShift inches toward the outer edge, so the spine-side
# margin is 1 in and the outer one 0.75 in. bookShift must match \bookshift
# in book_style.tex.
bookPieceGeometry='paperwidth=8.5in,paperheight=11in,left=0.875in,right=0.875in,top=1in,bottom=1in'
bookShift=0.125

# The cover, made by book_cover (exec/book_cover.py). In bookTitle, " | "
# marks a line break. Image paths are relative to DMC_book. coverPaper is
# the paper thickness per page: 0.002252 for white paper or standard color,
# 0.0025 cream, 0.002347 premium color.
bookTitle='Tales of Defiance to | Mind Control in the Modern Age'
bookSubtitle='Source Book for a Fall 2026 BOLLI Course'
bookAuthor='Scott Axelrod'
coverFrontImage='../images/stories_in_a_dystopian_arc.jpg'
coverBackImage='../mind_control_1/lenses.png'
coverTrim='8.5x11'
coverPaper=0.002252
# Back cover text, in markdown (blank lines separate paragraphs)
coverBlurb='In the fall of 2026, a group of lifelong learners at the Brandeis Osher
Lifelong Learning Institute spent five weeks with four stories of mind
control and the people who defy it: Dostoevsky'"'"'s *Notes from Underground*,
Orwell'"'"'s *1984*, the Wachowskis'"'"' *The Matrix*, and Ken Liu'"'"'s
"The Perfect Match."

The stories trace an arc from coercion to seduction to the algorithm. One
question ran through them: how do we retain our humanity, individually and
collectively, in the face of forces we perceive as systemic and destructive?

This book collects the course: homework, class presentations, essays,
imagined dialogues, and references.'
# Bottom band of the back cover, one line per line (the barcode goes to
# the right of these)
coverKeywords='Literature and Film, Mind Control, Dystopia
Surveillance, Artificial Intelligence, Lifelong Learning'
# Colors (hex). F3E7CE is the background color of lenses.png.
coverColors=(
  --front-color F3E7CE --title-color 5A3E1B
  --back-top-color F3E7CE --blurb-color 5A3E1B
  --band-color 5A3E1B --keywords-color E8C08A
  --spine-color 2E4A33 --spine-text-color FFFFFF
)

#############################################################################
# Helpers. ("command cp -f" and "command rm" skip aliases such as cp='cp -i'.)

# Run Python with pikepdf: $BOOK_PYTHON if set, else ../.venv, else python3.
_bk_python () {
    local py=python3
    if [[ -n $BOOK_PYTHON ]]; then
	py=$BOOK_PYTHON
    elif [[ -x $_bk_dir/$bookSiteRoot/.venv/bin/python3 ]]; then
	py=$_bk_dir/$bookSiteRoot/.venv/bin/python3
    fi
    if ! "$py" -c 'import pikepdf' 2>/dev/null; then
	echo "book: pikepdf not found for $py" >&2
	echo "  install it with: $bookSiteRoot/.venv/bin/pip install pikepdf" >&2
	return 2
    fi
    "$py" "$@"
}

# _bk_uptodate TARGET DEP...: true if TARGET exists and is newer than every
# DEP that exists. (Run from DMC_book.)
_bk_uptodate () {
    local target=$1 d
    shift
    [[ -f $target ]] || return 1
    for d in "$@"; do
	[[ -e $d && $d -nt $target ]] && return 1
    done
    return 0
}

_bk_pages () { pdfinfo "$1" 2>/dev/null | awk '/^Pages:/ {print $2}'; }

# The course PDFs in the last build of $1 (from build/$1.pieces)
_bk_piece_files () {
    [[ -f build/$1.pieces ]] && cut -d'|' -f4 "build/$1.pieces"
}

# Run pdflatex twice on $1.tex, with work files in folder $2 (outside
# Dropbox: a cut-off .aux file there can break the next run). On failure the
# log is copied to build/.
_bk_latex () {
    local job=$1 work=$2
    if ! { pdflatex -interaction=nonstopmode -halt-on-error -output-directory="$work" \
		"$job.tex" >/dev/null &&
	   pdflatex -interaction=nonstopmode -halt-on-error -output-directory="$work" \
		"$job.tex" >/dev/null; }; then
	command cp -f "$work/$job.log" "build/$job.log" 2>/dev/null
	echo "book: pdflatex failed on $job.tex, see DMC_book/build/$job.log. First error:" >&2
	grep -m1 -A4 '^!' "build/$job.log" >&2
	return 1
    fi
}

# _bk_links JOB WORK [extra options]: copy the links onto WORK/JOB.pdf
_bk_links () {
    local job=$1 work=$2
    shift 2
    _bk_python exec/book_links.py "$work/$job.pdf" "$work/$job.pieces" \
	--site-root "$bookSiteRoot" --site-urls "$bookSiteUrls" \
	--fit-width "$bookFitWidth" --fit-offset "$bookFitOffset" --shift "$bookShift" "$@"
}

# Build one version: $1 = print or pdf.
# The AI Assistance tables (front/ai_assistance.tex), from the pieces of the
# LaTeX pass just run: _bk_ai JOB WORKDIR
_bk_ai () {
    _bk_python exec/book_examine.py "$2/$1.pieces" --site-root "$bookSiteRoot" \
	--titles --tex "build/$1_ai.tex" >/dev/null
}

_bk_build () {
    local mode=$1 force=$2 job="DMC_book_$1" work rc=0 f
    local -a deps
    _bk_quiet=1 book_pieces || return 1
    book_front || return 1
    deps=("$job.tex" DMC_book_body.tex book_style.tex front/*.tex build/front/*.tex
	  exec/book_links.py exec/book_links_appendix.py exec/book_examine.py)
    while IFS= read -r f; do deps+=("$f"); done < <(_bk_piece_files "$job")
    # and every copy book_pieces made: a new copy replaces the site's PDF
    while IFS= read -r f; do deps+=("$f"); done < <(find build/pieces -name '*.pdf' 2>/dev/null)
    [[ $mode == pdf ]] && deps+=(build/front_cover.pdf build/back_cover.pdf)
    if [[ $force != -f ]] && _bk_uptodate "build/$job.pdf" "${deps[@]}"; then
	[[ -n $_bk_quiet ]] || echo "build/$job.pdf is up to date"
	return 0
    fi
    work=$(mktemp -d) || return 1
    local -a report=(--core-refs "$bookCoreReferences"
		     --tag-checked "${bookTagChecked[*]}")
    [[ $mode == pdf ]] && report=(--no-tag-check)   # book_print reports the tags
    # Print version:
    # 1. the book, with the contents and the Pages and Pieces table filled
    #    in; from its list of pieces, the AI Assistance tables
    #    (build/${job}_ai.tex, by exec/book_examine.py --tex)
    # 2. its links, then the links appendix from them, and the pages that
    #    links in the front matter go to (shown after them)
    # 3. the book again, with the appendix (its length changes the contents
    #    and the counts), and its links
    # PDF version (no links appendix): steps 1 and 3.
    if [[ $mode == print ]]; then
	{ _bk_latex "$job" "$work" && _bk_ai "$job" "$work" &&
	  _bk_links "$job" "$work" --quiet --page-refs "build/${job}_pagerefs.tex" &&
	  _bk_python exec/book_links_appendix.py "$work/$job.pdf" "build/${job}_links.tex" &&
	  _bk_latex "$job" "$work" &&
	  _bk_links "$job" "$work" "${report[@]}"; } || rc=1
    else
	{ _bk_latex "$job" "$work" && _bk_ai "$job" "$work" &&
	  _bk_latex "$job" "$work" &&
	  _bk_links "$job" "$work" "${report[@]}"; } || rc=1
    fi
    if (( rc == 0 )); then
	command cp -f "$work/$job.pdf" "$work/$job.pieces" "$work/$job.counts" build/
	echo "Wrote DMC_book/build/$job.pdf ($(_bk_pages "build/$job.pdf") pages)"
    fi
    command rm -rf "$work"
    return $rc
}

#############################################################################
# Commands. Each runs in a subshell in the DMC_book folder.

# The book's copies of the course documents and slides, made with the
# website's own pandoc build (_git_build_latex in ../make.sh), with these
# changes: no page numbers (exec/book_piece_header.tex; for slides, the
# metropolis frame number off), no table of contents (exec/book-notoc.lua),
# and the book's text width (bookPieceGeometry). Every course file in
# DMC_book_body.tex whose markdown is listed in filesToMake or
# filesForBeamer in make.sh is copied to build/pieces/<same path>.pdf (for a
# deck named <deck>_handout, the handout build of <deck>: each frame once,
# in its final form);
# \bookpiece uses that copy when there is one. Others (none at present) keep
# the site's PDF. Like make.sh, this rebuilds only what is out of date;
# -f rebuilds all.
book_pieces () (
    cd "$_bk_dir/$bookSiteRoot" || exit 1
    [[ -f make.sh ]] || { echo "book_pieces: no make.sh in the site folder" >&2; exit 1; }
    if ! grep -q DMC_PDF_OUT make.sh; then
	echo "book_pieces: make.sh can't build the book's copies yet (no DMC_PDF_OUT in" >&2
	echo "  _git_build_latex): see \"The book's copies\" in DMC_book/README_book.md" >&2
	exit 1
    fi
    . ./make.sh || exit 1
    local base entry mode n=0 kept=0
    local beamer=" " article=" "
    for entry in "${filesForBeamer[@]}"; do beamer+="${entry%% *} "; done
    for entry in "${filesToMake[@]}"; do article+="${entry%% *} "; done
    DMC_PDF_DEPS=("$_bk_dir/exec/book-notoc.lua" "$_bk_dir/exec/book_piece_header.tex"
		  "$_bk_dir/make_book.sh")
    local src
    while IFS= read -r base; do
	src=$base
	if [[ $base == *_handout && $beamer == *" ${base%_handout} "* ]]; then
	    src=${base%_handout}        # the handout build of a deck: one page per frame
	fi
	if [[ ! -f $src.md ]]; then
	    kept=$((kept + 1))
	elif [[ $beamer == *" $src "* ]]; then
	    mode=beamer
	    [[ $src != "$base" ]] && mode=beamer_handout
	    DMC_PDF_FLAGS=(-V themeoptions:numbering=none
			   --lua-filter="$_bk_dir/exec/book-notoc.lua")
	elif [[ $article == *" $base "* ]]; then
	    mode=article
	    DMC_PDF_FLAGS=(--include-in-header="$_bk_dir/exec/book_piece_header.tex"
			   --lua-filter="$_bk_dir/exec/book-notoc.lua")
	else
	    kept=$((kept + 1))
	fi
	[[ -f $src.md && ( $beamer == *" $src "* || $article == *" $src "* ) ]] || continue
	DMC_PDF_OUT="$_bk_dir/build/pieces/$base.pdf"
	DMC_PDF_NOTOC=1 DMC_PDF_GEOMETRY=$bookPieceGeometry
	mkdir -p "$(dirname "$DMC_PDF_OUT")"
	[[ $1 == -f ]] && command rm -f "$DMC_PDF_OUT"
	_git_build_latex "$mode" "$src" || exit 1
	n=$((n + 1))
    done < <(python3 "$_bk_dir/exec/book_piece_list.py" "$_bk_dir/DMC_book_body.tex")
    (( kept )) && [[ -z $_bk_quiet ]] && echo "book_pieces: $kept pieces use the site's PDF (no markdown, or not in filesToMake or filesForBeamer)"
    exit 0
)

# front/NAME.md -> build/front/NAME.tex, for \bookfront{NAME}{Title}. Write
# headings from "##" on (they are not listed in the contents), and links as
# from the course site's root folder, as on the website. A front/NAME.tex
# that you write yourself is used instead of front/NAME.md.
book_front () (
    cd "$_bk_dir" || exit 1
    mkdir -p build/front
    local md tex prefix="$bookSiteRoot/filters/prefix-links.lua"
    [[ -f $prefix ]] || prefix=
    for md in front/*.md; do
	[[ -f $md ]] || continue
	[[ $(basename "$md" | tr 'A-Z' 'a-z') == *readme* ]] && continue   # notes, not text
	tex="build/front/$(basename "${md%.md}").tex"
	if [[ $1 == -f ]] || ! _bk_uptodate "$tex" "$md" "$_bk_dir/make_book.sh" "$prefix" exec/book-pagerefs.lua; then
	    # prefix-links.lua (the website's filter): relative links become
	    # web addresses on the course site, as in the course PDFs, so LaTeX
	    # colors them like web links; book_links.py then points those
	    # whose page is in the book inside the book.
	    # book-pagerefs.lua: page numbers after links, in the print version
	    pandoc -f markdown -t latex --wrap=preserve \
		${prefix:+--lua-filter="$prefix"} --lua-filter=exec/book-pagerefs.lua \
		"$md" -o "$tex" || exit 1
	    echo "Wrote DMC_book/$tex"
	fi
    done
)

book_print () ( cd "$_bk_dir" && mkdir -p build && _bk_build print "$1" )

book_pdf () (
    cd "$_bk_dir" || exit 1
    mkdir -p build
    if [[ ! -f build/front_cover.pdf || ! -f build/back_cover.pdf ]]; then
	book_cover || exit 1
    fi
    _bk_build pdf "$1" || exit 1
    # (not when the site's copy is newer, e.g. made smaller by book_shrink)
    if ! _bk_uptodate "$bookSiteRoot/DMC_book.pdf" build/DMC_book_pdf.pdf; then
	command cp -f build/DMC_book_pdf.pdf "$bookSiteRoot/DMC_book.pdf"
	echo "Copied it to the course site as DMC_book.pdf ($(du -h "$bookSiteRoot/DMC_book.pdf" | cut -f1))"
    fi
)

# The KDP cover (needs the print version, for the spine width), and the
# trimmed front and back covers for the PDF version.
#   book_cover       the cover, if out of date
#   book_cover -f    the cover, rebuilt
#   book_cover -g    build/DMC_book_cover_guides.pdf, with trim, spine,
#                    safe-area and barcode outlines, for checking
book_cover () (
    cd "$_bk_dir" || exit 1
    # the print version must be current (for the page count); say nothing
    # if it already is
    _bk_quiet=1 book_print || exit 1
    local out=build/DMC_book_cover.pdf
    local -a extra=(--panels build)
    if [[ $1 == -g ]]; then
	out=build/DMC_book_cover_guides.pdf extra=(--show-guides)
    elif [[ $1 != -f ]] && _bk_uptodate "$out" build/DMC_book_print.pdf \
	    "$_bk_dir/make_book.sh" exec/book_cover.py "$coverFrontImage" "$coverBackImage" &&
	    [[ -f build/front_cover.pdf ]]; then
	echo "$out is up to date"
	exit 0
    fi
    _bk_python exec/book_cover.py --interior build/DMC_book_print.pdf --out "$out" \
	--title "$bookTitle" --subtitle "$bookSubtitle" --author "$bookAuthor" \
	--front-image "$coverFrontImage" --back-image "$coverBackImage" \
	--blurb "$coverBlurb" --keywords "$coverKeywords" \
	--trim "$coverTrim" --paper "$coverPaper" "${coverColors[@]}" "${extra[@]}"
)

# Pages and pieces of each kind in the last builds, from the counts LaTeX
# writes (build/*.counts). The same numbers as the Pages and Pieces page.
book_counts () (
    cd "$_bk_dir" || exit 1
    local job
    for job in DMC_book_print DMC_book_pdf; do
	[[ -f build/$job.counts ]] || continue
	echo "== build/$job.pdf"
	awk -F= '{v[$1] = $2}
	END {
	    covers = (v["inside"] > 0 ? 2 : 0) + (v["back"] > 0 ? 1 : 0)
	    coverp = (v["inside"] > 0 ? 1 : 0) + (v["back"] > 0 ? 1 : 0)
	    front = v["start"] - 1 - v["inside"] - v["frontblanks"]
	    app = v["appstart"] > 0 ? v["append"] - v["appstart"] + 1 : 0
	    fmt = "%6s %7s  %s\n"
	    printf fmt, "Pages", "Pieces", ""
	    if (covers) printf fmt, covers, coverp, "Covers"
	    printf fmt, front, 3 + v["fronts"], "Front matter: the pages numbered in roman numerals"
	    printf fmt, v["pages_presentation"], v["pieces_presentation"], "Class presentations"
	    printf fmt, v["pages_core"], v["pieces_core"], "Core"
	    printf fmt, v["pages_optional"], v["pieces_optional"], "Optional"
	    printf fmt, v["pages_class"], v["pieces_class"], "Class"
	    printf fmt, v["pages_extra"], v["pieces_extra"], "Extra"
	    printf fmt, v["pages_reference"], v["pieces_reference"], "Reference"
	    if (app > 0) printf fmt, app, 1, "Links appendix"
	    printf fmt, v["blanks"], "", "Blank pages"
	    sum = covers + front + v["pages_presentation"] + v["pages_core"] + v["pages_optional"] \
		+ v["pages_class"] + v["pages_extra"] + v["pages_reference"] + app + v["blanks"]
	    pieces = coverp + 3 + v["fronts"] + v["pieces_presentation"] + v["pieces_core"] \
		+ v["pieces_optional"] + v["pieces_class"] + v["pieces_extra"] + v["pieces_reference"] + (app > 0)
	    printf fmt, v["total"], pieces, "Total"
	    if (sum != v["total"]) printf "  (the rows add up to %d pages, not %d)\n", sum, v["total"]
	}' "build/$job.counts"
    done
)

# Make ../DMC_book.pdf smaller with Ghostscript (images at 150 dpi), keeping
# the original if that doesn't help. Check a few links afterwards.
book_shrink () (
    cd "$_bk_dir" || exit 1
    local in="$bookSiteRoot/DMC_book.pdf" tmp
    command -v gs >/dev/null || { echo "book_shrink: needs Ghostscript (brew install ghostscript)" >&2; exit 1; }
    tmp=$(mktemp -d) || exit 1
    gs -q -dNOPAUSE -dBATCH -dSAFER -sDEVICE=pdfwrite -dCompatibilityLevel=1.6 \
	-dPDFSETTINGS=/ebook -dDetectDuplicateImages=true \
	-sOutputFile="$tmp/small.pdf" "$in" || { command rm -rf "$tmp"; exit 1; }
    local before after
    before=$(wc -c < "$in") after=$(wc -c < "$tmp/small.pdf")
    if (( after < before )); then
	command cp -f "$tmp/small.pdf" "$in"
	echo "DMC_book.pdf: $((before / 1048576)) MB -> $((after / 1048576)) MB"
    else
	echo "DMC_book.pdf: Ghostscript didn't make it smaller; kept as is"
    fi
    command rm -rf "$tmp"
)

# The Week 1 presentation without slide numbers, in pieces/ (kept in git:
# it needs PowerPoint, so the scripts can't remake it). Two steps:
#   book_week1   1. makes pieces/<deck>_book.pptx from each deck in
#                   bookWeek1Decks: no slide numbers, no "Slides 3-4" agenda
#                   column (exec/book_pptx_nonumbers.py, needs python-pptx).
#                   Open each in PowerPoint and save it as PDF, next to it.
#   book_week1   2. once both PDFs are there: merges them as for the course
#                   site (bookWeek1Pages, pdftk), into bookWeek1Merged.
# Then DMC_book_body.tex uses bookWeek1Merged (without .pdf) in \bookslides.
bookWeek1Decks=(../mind_control_1/DMC_Week1_NotesFromUnderground_without_popups.pptx
		../mind_control_1/DMC_Week1_NotesFromUnderground.pptx)
bookWeek1Pages='A1-3 B3 A4-12 B12 A13-end'      # A: first deck, B: second
bookWeek1Merged=pieces/DMC_Week1_NotesFromUnderground_merge.pdf

book_week1 () (
    cd "$_bk_dir" || exit 1
    mkdir -p pieces
    local deck copy missing=0
    local -a pdfs=()
    for deck in "${bookWeek1Decks[@]}"; do
	copy="pieces/$(basename "${deck%.pptx}")_book.pptx"
	if [[ $1 == -f ]] || ! _bk_uptodate "$copy" "$deck" exec/book_pptx_nonumbers.py; then
	    _bk_python exec/book_pptx_nonumbers.py "$deck" "$copy" || exit 1
	fi
	pdfs+=("${copy%.pptx}.pdf")
	if ! _bk_uptodate "${copy%.pptx}.pdf" "$copy"; then
	    echo "  -> open DMC_book/$copy in PowerPoint and save it as PDF (same name, .pdf)"
	    missing=1
	fi
    done
    (( missing )) && exit 0
    if [[ $1 != -f ]] && _bk_uptodate "$bookWeek1Merged" "${pdfs[@]}"; then
	echo "$bookWeek1Merged is up to date"
	exit 0
    fi
    pdftk A="${pdfs[0]}" B="${pdfs[1]}" cat $bookWeek1Pages output "$bookWeek1Merged" || exit 1
    echo "Wrote DMC_book/$bookWeek1Merged ($(_bk_pages "$bookWeek1Merged") pages)"
)

# Remove everything the book commands made (build/), so the next book_all
# starts from scratch. Your files (front/, pieces/, the .tex files) and the
# site's DMC_book.pdf are not touched; book_pdf replaces DMC_book.pdf.
book_clean () (
    cd "$_bk_dir" || exit 1
    command rm -rf build
    echo "Removed DMC_book/build/"
)

# Publish the PDF version as a new GitHub Release, tagged book-YYYY-MM-DD
# (with -HHMM added if that tag exists). Runs book_all first, so the print
# version and cover are current too.
#   book_release        build what is out of date, then create the release
#   book_release -n     only show the tag and file it would use (no build)
book_release () (
    cd "$_bk_dir" || exit 1
    command -v gh >/dev/null || { echo "book_release: needs the GitHub CLI, gh (brew install gh; gh auth login)" >&2; exit 1; }
    local pdf="$bookSiteRoot/DMC_book.pdf" tag
    tag="book-$(date +%Y-%m-%d)"
    if gh release view "$tag" --repo "$bookReleaseRepo" >/dev/null 2>&1; then
	tag="book-$(date +%Y-%m-%d-%H%M)"
    fi
    if [[ $1 == -n ]]; then
	echo "would build what is out of date (book_all), then release $pdf as $tag in $bookReleaseRepo"
	exit 0
    fi
    # everything, not just the PDF version, so the print version never falls
    # behind what is on the web
    book_all || exit 1
    gh release create "$tag" "$pdf" --repo "$bookReleaseRepo" --latest \
	--title "Course book, $(date '+%B %e, %Y' | tr -s ' ')" \
	--notes "The PDF version of the course book, built $(date '+%B %e, %Y' | tr -s ' ')." || exit 1
    echo "Released $tag: https://github.com/$bookReleaseRepo/releases/latest/download/DMC_book.pdf"
)

# Download counts of the released PDFs, newest first, and the total
book_downloads () (
    command -v gh >/dev/null || { echo "book_downloads: needs the GitHub CLI, gh" >&2; exit 1; }
    gh api "repos/$bookReleaseRepo/releases" --paginate \
	--jq '.[] | "\(.tag_name)\t\([.assets[] | select(.name == "DMC_book.pdf") | .download_count] | add // 0)"' |
	awk -F'\t' '{ printf "%-24s %6d\n", $1, $2; t += $2 } END { printf "%-24s %6d\n", "Total", t }'
)

book_all () {
    book_print "$1" && book_cover "$1" && book_pdf "$1" && book_counts
}
