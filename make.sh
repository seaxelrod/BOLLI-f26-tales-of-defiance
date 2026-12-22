#!/bin/bash
# make.sh: build the website for "Tales of Defiance to Mind Control in the
# Modern Age" (BOLLI, Fall 2026) from its markdown sources. Source this file
# from the git folder, then run a command:
#
#     git> . ./make.sh
#     git> git_make_all             everything that is out of date
#
# Building (each step skips files whose output is newer than everything it
# is made from):
#     git_makehtml FILE [DEPS]      FILE.md -> FILE.html (with a contents)
#     git_makehtml_notoc FILE       the same, without a contents
#     git_makepdf FILE [DEPS]       FILE.md -> FILE.pdf (xelatex)
#     git_makebeamer FILE           a slide deck: FILE.md -> FILE.pdf
#     git_makebeamer_withnotes FILE     FILE_withnotes.pdf, notes on a 2nd screen
#     git_makebeamer_onlynotes FILE     FILE_onlynotes.pdf, the notes alone
#     git_makebeamer_handout FILE       FILE_handout.pdf, each frame once, in
#                                       its final form (for mailing)
#     git_make_local_pdf FILE.pdf   FILE_locallinks.pdf, with links to the
#                                   local copy of the site (exec/pdf_local_links.py)
#     git_makehtml_all              every file in filesToMake -> .html
#     git_makepdf_all               every file in filesToMake -> .pdf
#     git_makebeamer_all            every deck in filesForBeamer, all four builds
#     git_make_latest [FILE]        all builds of one deck (default: Week 5)
#     git_make_dev                  index_dev.html: index.html without the
#                                   lines marked @@DEV@@
#     git_make_all                  all of the above
#
# Cleaning:  git_clean_html, git_clean_pdf, git_clean_beamer remove the
#            built files (only those with a markdown source).
# Viewing:   git_testlocal serves the site at http://localhost:8000/
#            (exec/serve.py); git_pdfpc FILE.pdf presents a deck with pdfpc.
# Git:       git_push [comment]        commit everything and push
#            git_push_small [comment]  the same, leaving out files over 1 MB
#            git_dump_history [comment]  replace all history with one commit
# Checks:    funny_quote_search, funny_quote_all_search, generate_debug look
#            for curly quotes where they break the LaTeX build.
#
# The course book is built separately, by DMC_book/make_book.sh (see
# DMC_book/README_book.md); it uses _git_build_latex below for its copies of
# the course pieces.
#
# Needs pandoc, xelatex (with the metropolis Beamer theme and fontawesome5),
# and the Python in .venv (see README.md). Filters are in filters/.

# =======================
# Settings and file lists
# =======================

# The site's Python (.venv) comes first on the path
DMC_PYTHON_VENV_BIN=`pwd`"/.venv/bin"
export PATH="$DMC_PYTHON_VENV_BIN:$PATH"

# Contents for documents (PDF and HTML): two levels of headings
export TOCFLAGS_standard="--toc --toc-depth=2"
export TOCFLAGS="$TOCFLAGS_standard"

# Documents built as HTML and PDF: path without .md, then any files it
# includes or depends on (a change to them rebuilds it). Add
# "filters/highlight_pdf.py" to run that post-processing on the PDF.
export filesToMake=(
  # in index.html
  course_web_site_instructions
  "DMC_welcome  DMC_week1_homework.md"
  DMC_syllabus
  "DMC_preface DMC_preface_notes_from_underground.md DMC_preface_1984.md DMC_preface_thematrix.md DMC_preface_perfectmatch.md"
  "DMC_week1 DMC_week1_homework.md"
  "DMC_week2 DMC_week2_homework.md"
  "DMC_week3 DMC_week3_homework.md"
  "DMC_week4 DMC_week4_homework.md"
  "DMC_week5 DMC_week5_homework.md"
  "DMC_notes_on_notes  DMC_preface_notes_from_underground.md"
  "DMC_notes_on_1984   DMC_preface_1984.md"
  mind_control_1/DMC_cartoons
  mind_control_1/not_the_keys_of_a_piano_dialog
  materials/DMC_references_and_info
  materials/notes_from_underground/notes_from_underground_existentialist_philosphy_literature_philosophy_guy_transcript
  mind_control_extras/DMC_notesfrumunderground_context
  mind_control_extras/TheTriadChapter1
  mind_control_extras/DMC_protagonists_react_to_manifesto
  "mind_control_extras/DMC_question_responses_by_characters_and_students filters/highlight.lua"
  mind_control_extras/UndergroundBarbie
  mind_control_extras/DMC_Chronology
  mind_control_extras/PanelOfTheDefiant
  mind_control_extras/TwoKindsOfControl
  mind_control_extras/Foucault_timeline

  # not in index.html
  materials/DMC_bruner_narrative_theory
  materials/DMC_references_and_info_for_course_overall
  materials/notes_from_underground/NotesFromUnderground_CedarTranscript
  materials/notes_from_underground/NotesFromUnderground_CedarViewingGuide
  materials/notes_from_underground/notes_from_underground_references_and_info
  materials/1984/1984_references_and_info
  materials/1984/1984_radford_transcript
  materials/thematrix/thematrix_references_and_info
  materials/thematrix/TheMatrix_screenplay
  mind_control_2/Class2_Outlier_to_1984_md
  mind_control_3/the_matrix_and_the_philosophers
  mind_control_3/the_matrix_and_the_philosophers_AI_summaries
  mind_control_3/the_matrix_and_the_rest_of_us
  mind_control_3/the_matrix_and_the_rest_of_us_AI_summaries
  mind_control_3/simulation_rogan_musk
  mind_control_3/simulation_rogan_musk_AI_summaries
  materials/thematrix/Behind_the_Musk_Documentary
  materials/thematrix/AlexGibneyOnMusk_summary
  mind_control_3/underground_man_responds_to_musk
  materials/perfect_match/perfect_match_references_and_info
  materials/wrapup/wrapup_references_and_info
  mind_control_4/transition_to_perfectmatch
  mind_control_4/TillyHelpsScottPrepareForWeek4
  "mind_control_4/ThePerfectMatch_Highlighted filters/highlight.lua"
  mind_control_4/week4_quote_anchors
  materials/perfect_match/surveillance_capitalism_youtube_summary
  mind_control_4/PerfectMatch_SummaryWithConcepts
  mind_control_4/Claude_compact_notes_midDraft8
  mind_control_4/week4_click_guide
  mind_control_4/digital_technologies_market_cap_20121212_to_20261122
  mind_control_4/Week4_presentation_TOC
  mind_control_4/perfect_match_youtube_summary
  mind_control_5/Big_Babies_Having_Tantrums
  mind_control_5/asimov_rationality_youtube_transcript
  mind_control_5/notes_from_a_spare_room
)

# Slide decks (Beamer), in the same form
export filesForBeamer=(
  mind_control_3/week3_presentation
  mind_control_4/week4_presentation
  mind_control_5/week5_presentation
)

# ====================
# Helpers
# ====================

# is_newer_than_all TARGET DEP...: true if TARGET exists and is newer than
# every DEP. A missing DEP gives a warning and counts as newer.
is_newer_than_all() {
  local target="$1"
  shift

  # Target must exist
  if [[ ! -e "$target" ]]; then
    return 1
  fi

  for dep in "$@"; do
    # Fail if dependency does not exist
    if [[ ! -e "$dep" ]]; then
      echo "Warning:  $dep does not exist"
      return 1
    fi

    # If target is NOT newer than dep, it fails
    if [[ ! "$target" -nt "$dep" ]]; then
      return 1
    fi
  done

  return 0
}

# _lookup_deps FILE: the dependencies listed for FILE in filesToMake or
# filesForBeamer
_lookup_deps() {
    local target="$1"
    local item
    for item in "${filesToMake[@]}" "${filesForBeamer[@]}"; do
        local entry=($item)
        if [[ "${entry[0]}" == "$target" ]]; then
            if [[ ${#entry[@]} -gt 1 ]]; then
                echo "${entry[@]:1}"
            fi
            return 0
        fi
    done
}

# ==========================================
#  Core engine: markdown to HTML
# ==========================================
# _git_build_html MODE FILE [DEPS]: MODE is toc (add a contents unless the
# file's YAML says toc: false or toc-html: false) or notoc. Pages get the
# site's header.html, styles.css and nav-sync.js, with a timestamp so
# browsers reload them.
_git_build_html () {
    local mode=$1
    local filebase=$2
    shift 2
    local deps=("$@")

    if [[ ${#deps[@]} -eq 0 ]]; then
        deps=($(_lookup_deps "$filebase"))
    fi

    thisDir=`pwd`
    if [[ ! `basename $thisDir` == "git" ]]; then
        echo "Error: $0 must run from git directory"
        return 1
    fi

    local src="${filebase}.md"
    local out="${filebase}.html"

    # Recompile if output doesn't exist OR dependencies are newer
    if is_newer_than_all "$out" "$src" "header.html" "filters/table-pipe.lua" "filters/pandoc_markdown_dual_tables.py" "${deps[@]}"; then
        : # echo "$out is up to date."
    else
        echo "Compiling $src -> $out (HTML mode: $mode)..."
        filterDir="${thisDir}/filters"
        TIMESTAMP=`timestring` # or $(date +%s)

        # Relative path back to the site root: "../" per folder level
        # 1. Strip away all characters EXCEPT slashes
        local slashes="${filebase//[^\/]/}"
        # 2. Replace every remaining slash with "../"
        local REL_PREFIX="${slashes//\//../}"

        local mode_flags=""
        if [[ "$mode" == "toc" ]]; then
            # Add --toc UNLESS 'toc: false' or 'toc-html: false' is found in the file
            if ! grep -Eq "^(toc|toc-html):\s*false" "$src"; then
                mode_flags="--toc --toc-depth=2"
            fi
        fi

        pandoc "$src" -s \
         --lua-filter="${filterDir}/pandoc-include.lua" \
         --lua-filter="${filterDir}/highlight.lua" \
         --lua-filter="${filterDir}/table-pipe.lua" \
         -H "${thisDir}/header.html" \
         --variable header-includes="<script src=\"${REL_PREFIX}nav-sync.js?v=$TIMESTAMP\"></script>" \
         --css="${REL_PREFIX}styles.css?v=$TIMESTAMP" \
         $mode_flags \
         -o "$out"
    fi
}

git_makehtml () {
    _git_build_html "toc" "$@"
}

git_makehtml_notoc () {
    _git_build_html "notoc" "$@"
}

# ==========================================
#  Core engine: markdown to LaTeX/PDF
# ==========================================
# _git_build_latex MODE FILE [DEPS]: MODE is article, beamer,
# beamer_withnotes, beamer_onlynotes or beamer_handout. Runs pandoc with
# xelatex in the file's own folder (so includes and relative paths work),
# with header.tex and the filters:
#   pandoc-include.lua      "!include file.md" paragraphs
#   highlight.lua           <YELLOW>...</YELLOW> etc. highlighting
#   toc-if-headings.lua     no contents for a file without headings
#   table-pipe.lua          table formatting
#   prefix-links.lua        relative links -> course website addresses
#   straighten-quotes.lua   curly quotes where they break LaTeX
#   pdf-anchors.lua         PDF anchors for #ids (links into the PDF)
#   beamer-section-anchors.lua  PDF anchors on deck section title pages
#
# For the book (DMC_book/make_book.sh, book_pieces), these optional
# variables change a build; they are unset for the website:
#   DMC_PDF_OUT        output file (absolute path) instead of <filebase>.pdf
#   DMC_PDF_NOTOC      if set: no --toc
#   DMC_PDF_GEOMETRY   page geometry instead of margin=1in
#   DMC_PDF_FLAGS      array: more pandoc options, after the usual ones
#   DMC_PDF_DEPS       array: more files the output depends on
_git_build_latex () {
    local mode=$1
    local filebase=$2
    shift 2  # shift off mode and filebase to leave only the dependencies
    local deps=("$@")

    if [[ ${#deps[@]} -eq 0 ]]; then
        deps=($(_lookup_deps "$filebase"))
    fi

    thisDir=`pwd`
    if [[ ! `basename $thisDir` == "git" ]]; then
        echo "Error: $0 must run from git directory"
        return 1
    fi

    local src="${filebase}.md"
    local out=""

    # Set output filename based on mode
    if [[ "$mode" == "beamer" ]]; then
        out="${filebase}.pdf"
    elif [[ "$mode" == "beamer_withnotes" ]]; then
        out="${filebase}_withnotes.pdf"
    elif [[ "$mode" == "beamer_onlynotes" ]]; then
        out="${filebase}_onlynotes.pdf"
    elif [[ "$mode" == "beamer_handout" ]]; then
        out="${filebase}_handout.pdf"
    else
        out="${filebase}.pdf"
    fi
    if [[ -n "$DMC_PDF_OUT" ]]; then
        out="$DMC_PDF_OUT"
    fi

    # Check if native PDF highlight post-processing is requested via dependencies
    local use_hl_pdf=0
    for dep in "${deps[@]}"; do
        if [[ "$dep" == "filters/highlight_pdf.py" ]]; then
            use_hl_pdf=1
            break
        fi
    done

    # Recompile if output doesn't exist OR dependencies are newer
    if is_newer_than_all "$out" "$src" "header.tex" "filters/pandoc-include.lua" "filters/prefix-links.lua" "filters/table-pipe.lua" "filters/pandoc_markdown_dual_tables.py" "filters/pdf-anchors.lua" "filters/beamer-section-anchors.lua" "${deps[@]}" "${DMC_PDF_DEPS[@]}"; then
        : # echo "$out is up to date."
    else
        echo "Compiling $src -> $out ($mode)..."
        filterDir="${thisDir}/filters"
        dir=$(dirname "$filebase")
        src_file=$(basename "$src")
        out_file=$(basename "$out")
        if [[ -n "$DMC_PDF_OUT" ]]; then
            out_file="$DMC_PDF_OUT"
        fi

        # Set flags based on mode
        local format_flags=""
        local notes_flags=()

        if [[ "$mode" == *"beamer"* ]]; then
            # Beamer handles its own margins, geometry, and TOC
            format_flags="-t beamer -V theme:metropolis"

            # Dynamically inject note options for specific builds
            notes_flags=()
            if [[ "$mode" == "beamer_withnotes" ]]; then
                # pgfpages misplaces links inside notes (they land on the slide),
                # so strip links from notes in this build only
                notes_flags=(-V header-includes='\usepackage{pgfpages}'
                             -V header-includes='\setbeameroption{show notes on second screen=right}'
                             --lua-filter="${filterDir}/notes-nolinks.lua")
            elif [[ "$mode" == "beamer_onlynotes" ]]; then
                notes_flags=(-V header-includes='\setbeameroption{show only notes}'
                             -V classoption:handout)
            elif [[ "$mode" == "beamer_handout" ]]; then
                # one page per frame in its final form, no notes (for mailing)
                notes_flags=(-V classoption:handout)
            fi
        else
            # Standard article geometry and TOC
            local geometry="${DMC_PDF_GEOMETRY:-margin=1in}"
            if [[ -z "$DMC_PDF_NOTOC" ]] && ! grep -Eq "^(toc|toc-latex):\s*false" "$src"; then
                format_flags="$TOCFLAGS -V geometry:$geometry"
            else
                format_flags="-V geometry:$geometry"
            fi
        fi

        local pandoc_env=()
        if [[ "$use_hl_pdf" -eq 1 ]]; then
            pandoc_env=(HL_PDF_PLAIN=1)
        fi

        (cd "$dir"
         env "${pandoc_env[@]}" pandoc $format_flags "${notes_flags[@]}" --pdf-engine=xelatex -s "$src_file" \
         -V monofont="Courier New" \
         -M doc_dir="$dir" \
         --include-in-header="${thisDir}/header.tex" \
         --lua-filter="${filterDir}/pandoc-include.lua" \
         --lua-filter="${filterDir}/highlight.lua" \
         --lua-filter="${filterDir}/toc-if-headings.lua" \
         --lua-filter="${filterDir}/table-pipe.lua" \
         --lua-filter="${filterDir}/prefix-links.lua" \
         --lua-filter="${filterDir}/straighten-quotes.lua" \
         --lua-filter="${filterDir}/pdf-anchors.lua" \
         --lua-filter="${filterDir}/beamer-section-anchors.lua" \
         --math-method=mathjax \
         -V colorlinks=true -V linkcolor=blue -V urlcolor=blue -V toccolor=blue \
         "${DMC_PDF_FLAGS[@]}" \
         -o "$out_file" || exit 1

         if [[ "$use_hl_pdf" -eq 1 ]]; then
             echo Running: "${thisDir}/.venv/bin/python3" "${filterDir}/highlight_pdf.py" "$src_file" "$out_file"
             "${thisDir}/.venv/bin/python3" "${filterDir}/highlight_pdf.py" "$src_file" "$out_file" || exit 1
         fi
        )
    fi
}

git_makepdf () {
    _git_build_latex "article" "$@"
}

git_makebeamer () {
    _git_build_latex "beamer" "$@"
}

git_makebeamer_withnotes () {
    _git_build_latex "beamer_withnotes" "$@"
}

git_makebeamer_onlynotes () {
    _git_build_latex "beamer_onlynotes" "$@"
}

git_makebeamer_handout () {
    _git_build_latex "beamer_handout" "$@"
}

# ==================================
# Building everything
# ==================================

git_makehtml_all () {
    for fileArgs in "${filesToMake[@]}"
    do
        # Unquoted fileArgs allows Bash to split "base dep1 dep2" into separate arguments
        git_makehtml $fileArgs || return 1
    done
}

git_makepdf_all () {
    for fileArgs in "${filesToMake[@]}"
    do
        git_makepdf $fileArgs || return 1
    done
}

# git_make_local_pdf FILE.pdf: FILE_locallinks.pdf, with the course-site
# links pointing to the local copy (http://localhost:8000/), for presenting
# from this computer
git_make_local_pdf () {
    local src=$1
    local out="${src%.pdf}_locallinks.pdf"

    if is_newer_than_all "$out" "$src"; then
        : echo "$out is up to date."
    else
        echo "Changing $src -> $out"
        .venv/bin/python3 exec/pdf_local_links.py "$src"
    fi
}

git_makebeamer_all () {
    for fileArgs in "${filesForBeamer[@]}"
    do
        local -a args=($fileArgs)
        git_makebeamer_withnotes $fileArgs || return 1
        git_make_local_pdf "${args[0]}_withnotes.pdf" || return 1
        git_makebeamer $fileArgs || return 1
        git_makebeamer_onlynotes $fileArgs || return 1
        git_makebeamer_handout $fileArgs || return 1
    done
}

# git_make_latest [FILE]: all builds of the deck being worked on
git_make_latest() {
    if [ "$#" -eq 0 ]; then
        # draftNum=2
        # src="mind_control_5/week5_presentation_draft${draftNum}"
        src="mind_control_5/week5_presentation"
    else
        src="$1"
    fi
    echo "git_make_latest: src=$src"
    git_makebeamer_withnotes "$src"  || return 1
    git_make_local_pdf  "${src}_withnotes.pdf" || return 1
    git_makebeamer "$src"            || return 1
    git_makebeamer_handout "$src"    || return 1
    git_makebeamer_onlynotes "$src"  || return 1
}

git_make_all() {
    # after this, should be able to view files locally at: file:///Users/axelrod/Library/CloudStorage/Dropbox/sync/writing/j26/2026f_BOLLI/2026f_mind_control/git/index.html
    git_make_latest    || return 1;
    git_makebeamer_all || return 1;
    git_makehtml_all   || return 1;
    git_makepdf_all    || return 1;
    git_make_dev       || return 1;
}

# ==================================
# Cleaning
# ==================================

git_clean_html () {
    for fileArgs in "${filesToMake[@]}"; do
        local args=($fileArgs)
        local basefile="${args[0]}"
        if [ ! -f "${basefile}.md" ]; then
           echo "${basefile}.md not found, not removing .html file"
           continue
        fi
        echo "removing ${basefile}.html"
        /bin/rm -f "${basefile}.html"
    done
}

git_clean_pdf () {
    for fileArgs in "${filesToMake[@]}"; do
        local args=($fileArgs)
        local basefile="${args[0]}"
        if [ ! -f "${basefile}.md" ]; then
           echo "${basefile}.md not found, not removing .pdf file"
           continue
        fi
        echo "removing ${basefile}.pdf"
        /bin/rm -f "${basefile}.pdf"
    done
}

git_clean_beamer () {
    for fileArgs in "${filesForBeamer[@]}"; do
        local args=($fileArgs)
        local basefile="${args[0]}"
        if [ ! -f "${basefile}.md" ]; then
           echo "${basefile}.md not found, not removing Beamer PDF files"
           continue
        fi
        echo "removing ${basefile} Beamer PDFs"
        /bin/rm -f "${basefile}.pdf"
        /bin/rm -f "${basefile}_onlynotes.pdf"
        /bin/rm -f "${basefile}_withnotes.pdf"
        /bin/rm -f "${basefile}_handout.pdf"
    done
}

# ==========================
# Viewing the site locally
# ==========================

# git_testlocal: serve the site at http://localhost:8000/ without caching
# (exec/serve.py), so edits show on reload
git_testlocal () {
    python3 exec/serve.py
}

# older versions: with browser caching, and an inline no-cache server
git_testlocal_allowcache  () {
    open http://localhost:8000/index.html
    python3 -m http.server 8000
}

git_testlocal_old  () {
python3 -c "import http.server, socketserver;
class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-store, no-cache, must-revalidate')
        super().end_headers()
socketserver.TCPServer(('', 8000), NoCacheHandler).serve_forever()"
}

# =======================
# Git
# =======================

# git_push [comment]: commit every change and push (default comment "changes")
git_push () {
    if [ -z "$1" ]; then
        comment="changes";
    else
        comment="$*";
    fi
    echo "pushing with comment: '$comment'"
    git add .
    git commit -m "$comment"
    git push
}

git_push_small () {
    # Like git_push, but leaves out new or changed files over 1 MB (or
    # $DMC_SMALL_LIMIT bytes), such as rebuilt PDFs. They stay changed in
    # your folder; a later git_push commits them.
    local limit=${DMC_SMALL_LIMIT:-1048576}
    local comment="${*:-changes}"
    local f size skipped=0
    git add -A . || return 1
    while IFS= read -r -d '' f; do
        [[ -f $f ]] || continue
        size=$(wc -c < "$f")
        if (( size > limit )); then
            git reset -q HEAD -- "$f"
            printf '  left out (%d MB): %s\n' $(( (size + 524288) / 1048576 )) "$f"
            skipped=$((skipped + 1))
        fi
    done < <(git diff --cached --name-only -z --diff-filter=AMR)
    if git diff --cached --quiet; then
        echo "nothing small to push"
        return 0
    fi
    echo "pushing with comment: '$comment' ($skipped large files left out)"
    git commit -m "$comment" && git push
}

git_dump_history () {
    # Replace the whole history, here and on GitHub, with one commit holding
    # the files as they are now (as if freshly checked in). Old versions of
    # files (e.g. rebuilt PDFs) are then gone for good, here and on GitHub.
    #   git_dump_history [comment]
    # Asks before doing anything. Refuses if there are uncommitted changes,
    # so the new commit matches your last one: run git_push first.
    local comment="${*:-Fresh start: history cleared}"
    local branch remote
    branch=$(git symbolic-ref --short HEAD) || return 1
    remote=$(git config "branch.$branch.remote") || { echo "no remote for $branch" >&2; return 1; }
    if [[ -n $(git status --porcelain) ]]; then
        echo "git_dump_history: uncommitted changes; commit or push them first (git status)" >&2
        return 1
    fi
    echo "This deletes all history of '$branch', here and on $remote ($(git remote get-url "$remote")),"
    echo "keeping only the current files. Repository size now: $(du -sh "$(git rev-parse --git-dir)" | cut -f1)"
    printf "Type yes to go ahead: "
    local answer
    read -r answer
    [[ $answer == yes ]] || { echo "Nothing changed."; return 1; }
    git checkout -q --orphan _fresh_history &&       # a branch with no history
    git add -A . &&
    git commit -q -m "$comment" &&
    git branch -D "$branch" >/dev/null &&
    git branch -m "$branch" &&                       # take the old name
    git push -f "$remote" "$branch" &&               # replace it on GitHub
    git branch -u "$remote/$branch" >/dev/null &&
    git reflog expire --expire=now --all &&          # forget old commits here
    git gc -q --prune=now || return 1
    echo "Done. Repository size now: $(du -sh "$(git rev-parse --git-dir)" | cut -f1)"
}

# =======================
# Presenting
# =======================

git_pdfpc () {
    # e.g. git_pdfpc week3_presentation_beamer.pdf
    env GST_PLUGIN_SCANNER_1_0=/usr/bin/true pdfpc  $1 &
}

# =====================
# Development
# =====================

# git_make_dev: index_dev.html, which is index.html without the lines marked
# @@DEV@@
git_make_dev() {
    if is_newer_than_all index_dev.html index.html; then
        :
    else
        echo "Creating: index_dev.html"
        fgrep -v '@@DEV@@' index.html > index_dev.html
    fi
}

# Curly quotes in markdown where LaTeX can't take them: in URLs, inline
# code, and code blocks
funny_quote_all_search () {
    grep -rnE "\([^\)]*[“”‘’][^\)]*\)|\<[^\>]*[“”‘’][^\>]*\>" ./*.md ./*/*.md ./*/*/*.md
}

funny_quote_search () {
    echo 'In backticks: '
    grep -rnE '`[^`]*[“”‘’][^`]*`' . --include="*.md"
    echo
    echo ' In URLs: '
    grep -rnE '\([^)]*[“”‘’][^)]*\)|<[^>]*[“”‘’][^>]*>' . --include="*.md"
    echo
    echo 'In 4-space indents (code blocks)'
    grep -rnE '^ {4,}.*[“”‘’]' . --include="*.md"
    echo
}

# generate_debug: build DMC_preface.md to debug.tex and report where curly
# quotes or missing characters break the LaTeX build
generate_debug () {
    pandoc DMC_preface.md -s \
      --lua-filter=filters/pandoc-include.lua \
      -V header-includes='\tracinglostchars=3' \
      -o debug.tex

    echo 'Checking for Pandoc passthrough macros:'
    grep -nE '\\(passthrough|lstinline).*?[“”‘’]' debug.tex
    echo

    echo 'In fenced code block: '
    cat debug.tex | awk '/\\begin\{(verbatim|Highlighting)\}/{f=1} /\\end\{(verbatim|Highlighting)\}/{f=0} f && /[“”‘’]/{print "Line " NR ": " $0}'
    echo

    echo 'In inline LaTeX macros: '
    grep -nE '(\\texttt|\\url|\\href|\\verb).*?[“”‘’]' debug.tex
    echo

    echo 'Running xelatex and extracting warning from log:'
    xelatex debug.tex >/dev/null
    grep -C 5 "Missing character: There is no" debug.log
    echo

    echo 'Compiling to trap the exact line number:'
    xelatex -halt-on-error debug.tex >/dev/null
    echo
}

# git_beamer_template: print pandoc's Beamer template
git_beamer_template () {
    pandoc -D beamer
}
