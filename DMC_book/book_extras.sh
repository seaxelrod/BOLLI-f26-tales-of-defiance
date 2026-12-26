#!/bin/bash
# book_extras.sh: book commands that don't build anything. Source this file
# (it also sources make_book.sh), then run a command:
#
#     git> . DMC_book/book_extras.sh
#     git> book_downloads_log     add a line to the downloads log
#
# They live here, not in make_book.sh, because a change to make_book.sh
# rebuilds every piece of the book (it is a dependency of all of them).
#
# Commands:
#     book_downloads_log  logs the first line of book_downloads (the newest
#                         release and its download count) in
#                         bookDownloadsLog, after a timestamp
#                         (YYYYMMDDHHMM), e.g.
#                         202612261009 book-2026-12-24              13
#                         If the log's last line already has that same
#                         release and count, only its timestamp is
#                         updated (the time of the last check); otherwise
#                         a new line is added. Shows the line. Needs gh.
#
# Comments in the log: add them by hand after a "#", at the end of a line
# or on a line of their own. A last line with a comment never counts as
# unchanged, so the next check adds a new line below it and the comment
# stays as written.

[[ " ${BASH_SOURCE[*]} " == *make_book.sh* ]] ||
    . "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/make_book.sh"

# The downloads log (relative to DMC_book). Not git-ignored: commit it if
# you want the history kept.
bookDownloadsLog='book_downloads.log'

book_downloads_log () (
    cd "$_bk_dir" || exit 1
    local first now last tmp
    first=$(book_downloads | head -n 1) || exit 1
    [[ -n $first ]] || { echo "book_downloads_log: book_downloads gave no output" >&2; exit 1; }
    now=$(date +%Y%m%d%H%M)
    [[ -s $bookDownloadsLog ]] && last=$(tail -n 1 "$bookDownloadsLog")
    # unchanged: the last line is "<timestamp> <same text>", with no comment
    if [[ -n $last && $last != *'#'* && ${last#* } == "$first" ]]; then
	tmp=$(mktemp) || exit 1
	sed '$d' "$bookDownloadsLog" > "$tmp" && echo "$now $first" >> "$tmp" &&
	    command cp -f "$tmp" "$bookDownloadsLog"
	command rm -f "$tmp"
	echo "unchanged, timestamp updated: $now $first"
    else
	echo "$now $first" >> "$bookDownloadsLog"
	echo "added: $now $first"
    fi
)
