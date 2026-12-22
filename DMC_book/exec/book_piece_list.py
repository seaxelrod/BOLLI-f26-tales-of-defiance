#!/usr/bin/env python3
"""List the course-site files that DMC_book_body.tex puts in the book.

    book_piece_list.py DMC_book_body.tex

Prints one line per \\bookpiece or \\bookslides whose path starts with
"../" (a file on the course site): the path relative to the site root,
without extension, e.g. "mind_control_3/week3_presentation". Comment lines
are skipped. Used by book_pieces in make_book.sh.
"""
import re
import sys

text = ''.join(line for line in open(sys.argv[1], encoding='utf-8')
               if not line.lstrip().startswith('%'))
OPT = r'(?:\[(?:[^\[\]{}]|\{[^{}]*\})*\])?'
for m in re.finditer(r'\\book(piece|slides)\s*' + OPT + r'\s*((?:\{[^{}]*\}\s*){1,2})', text):
    args = re.findall(r'\{([^{}]*)\}', m.group(2))
    path = args[1] if m.group(1) == 'piece' and len(args) > 1 else args[0]
    path = path.strip()
    if path.startswith('../'):
        print(path[3:])
