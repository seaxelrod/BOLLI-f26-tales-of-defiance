#!/bin/bash
# book_examine.sh: how much of the book was written with AI help. Source
# this file (it also sources make_book.sh), then run:
#
#     git> . DMC_book/book_examine.sh
#     git> book_examine          the table
#     git> book_examine -l       the table, and the pieces it found (files)
#     git> book_examine -t       the table, and the pieces it found (titles)
#
# For the tags core, optional, class and extra: how many pieces, and pages,
# have Claude or Gemini in their markdown's YAML header (e.g. author:
# "Scott, assisted by Claude Anthropicson"), and their share of the total
# (exec/book_examine.py). It reads the last print build
# (build/DMC_book_print.pieces and the piece PDFs), so nothing is rebuilt:
# run book_all once, then book_examine as often as you like.
#
# For now this file sources make_book.sh. Later make_book.sh can source
# this file instead; the line below skips sourcing make_book.sh when this
# file is being sourced from it.

[[ " ${BASH_SOURCE[*]} " == *make_book.sh* ]] ||
    . "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/make_book.sh"

book_examine () (
    cd "$_bk_dir" || exit 1
    [[ -f build/DMC_book_print.pieces ]] || { echo "book_examine: run book_print first" >&2; exit 1; }
    local -a extra=()
    [[ $1 == -l ]] && extra=(--list)
    [[ $1 == -t ]] && extra=(--titles)
    _bk_python exec/book_examine.py build/DMC_book_print.pieces \
	--site-root "$bookSiteRoot" "${extra[@]}"
)
