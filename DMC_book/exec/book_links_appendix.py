#!/usr/bin/env python3
"""Write a LaTeX appendix listing the web links in the course book.

For a printed copy of the book, where links can't be clicked:

    book_links_appendix.py build/DMC_book_print.pdf build/DMC_book_print_links.tex

reads the book (after book_links.py has copied the links onto its pages)
and writes a table with one row per web link: the page number printed in
the book (roman in the front matter), the link's text, and the URL. Links between pieces of the book
are not listed, since the page numbers already serve for those. A link that
appears more than once on the same page is listed once.

Pages up to the appendix itself (named destination "book-links-appendix",
if there is one yet) are read. The heading and the marks around the table
are added by \\booklinksappendix in book_style.tex.

The link text is the text under the link on the page, found with pdftotext
(poppler), the same package as pdfinfo.

Needs pikepdf and pdftotext. make_book.sh runs this (book_print, book_pdf).
"""
import html
import re
import subprocess
import sys
import unicodedata
from urllib.parse import quote

import pikepdf
from pikepdf import Name

MAX_TEXT = 90           # longer link texts are shortened with "..."


def dest_page(pdf, name):
    """Page index of a named destination, or None."""
    root = pdf.Root
    if '/Names' not in root or '/Dests' not in root.Names:
        return None
    nt = pikepdf.NameTree(root.Names.Dests)
    if name not in nt:
        return None
    d = nt[name]
    if isinstance(d, pikepdf.Dictionary):
        d = d.D
    target = d[0]
    for i, pg in enumerate(pdf.pages):
        if pg.obj.objgen == target.objgen:
            return i
    return None


def page_words(book_path, first, last):
    """{page index: (height, [(xMin, yMin, xMax, yMax, word), ...])} via pdftotext."""
    out = subprocess.run(
        ['pdftotext', '-bbox', '-f', str(first + 1), '-l', str(last + 1),
         book_path, '-'],
        capture_output=True, text=True, check=True).stdout
    pages, i = {}, first
    for page in re.split(r'<page ', out)[1:]:
        h = float(re.search(r'height="([\d.]+)"', page).group(1))
        words = [(float(a), float(b), float(c), float(d), html.unescape(w))
                 for a, b, c, d, w in re.findall(
                     r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" '
                     r'yMax="([\d.]+)">(.*?)</word>', page)]
        pages[i] = (h, words)
        i += 1
    return pages


def text_in(rect, height, words):
    """The words whose centers fall inside a link rectangle (PDF coordinates,
    origin bottom left; pdftotext's origin is top left)."""
    x0, y0, x1, y1 = rect
    top, bottom = height - max(y0, y1), height - min(y0, y1)
    left, right = min(x0, x1), max(x0, x1)
    return [w for (a, b, c, d, w) in words
            if left - 1 <= (a + c) / 2 <= right + 1
            and top - 1 <= (b + d) / 2 <= bottom + 1]


def tex_text(s):
    """Escape text for LaTeX, keeping characters pdflatex can typeset."""
    s = unicodedata.normalize('NFKC', s)          # e.g. "ﬁ" ligature -> "fi"
    keep = set('‘’“”–—…•€')
    s = ''.join(ch if ord(ch) < 256 or ch in keep else '?' for ch in s)
    # control characters (pdftotext gives some for unusual glyphs): drop them
    s = ''.join(ch for ch in s if ch >= ' ' and not 0x7f <= ord(ch) < 0xa0)
    out = []
    for ch in s:
        if ch == '\\':
            out.append(r'\textbackslash{}')
        elif ch in '&%$#_{}':
            out.append('\\' + ch)
        elif ch == '~':
            out.append(r'\textasciitilde{}')
        elif ch == '^':
            out.append(r'\textasciicircum{}')
        else:
            out.append(ch)
    return ''.join(out)


def tex_url(u):
    """A URL that \\url can typeset: ASCII only, no braces or backslashes."""
    return quote(u, safe=":/?#[]@!$&'()*+,;=%~-._")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    book_path, out_path = sys.argv[1:]
    book = pikepdf.open(book_path)

    first = 0
    end = dest_page(book, 'book-links-appendix')
    last = (end if end is not None else len(book.pages)) - 1
    words = page_words(book_path, first, last)

    rows = []                     # (page number, text, url)
    for i in range(first, last + 1):
        height, ws = words.get(i, (float(book.pages[i].mediabox[3]), []))
        seen = set()              # urls already listed for this page
        cur_url, cur_row = None, None   # the link the last annotation was part of
        for a in book.pages[i].obj.get('/Annots', []):
            act = a.get('/A')
            if a.get('/Subtype') != Name.Link or act is None \
                    or act.get('/S') != Name.URI:
                cur_url, cur_row = None, None
                continue
            url = str(act.URI)
            if not re.match(r'^[a-zA-Z][a-zA-Z0-9+.-]*:', url):
                cur_url, cur_row = None, None   # relative links mean nothing on paper
                continue
            text = ' '.join(text_in([float(v) for v in a.Rect], height, ws))
            if url == cur_url:
                # the same link, continued on the next line
                if cur_row is not None:
                    r = rows[cur_row]
                    rows[cur_row] = (r[0], (r[1] + ' ' + text).strip(), r[2])
            elif url in seen:
                cur_url, cur_row = url, None    # a repeat on this page: skip it
            else:
                seen.add(url)
                cur_url, cur_row = url, len(rows)
                rows.append((book.pages[i].label or str(i + 1), text, url))

    with open(out_path, 'w') as f:
        f.write('% Written by book_links_appendix.py from ' + book_path + '\n')
        f.write(r'''{\footnotesize
\setlength{\LTleft}{0pt}\setlength{\LTright}{0pt}
\begin{longtable}{@{}r@{\hspace{1em}}>{\raggedright\arraybackslash}p{0.36\linewidth}@{\hspace{1em}}p{0.52\linewidth}@{}}
\textbf{Page} & \textbf{Link} & \textbf{Web address}\\ \hline
\endhead
''')
        for page, text, url in rows:
            # trailing punctuation belongs to the sentence, not the link
            text = re.sub(r'\s+', ' ', text).strip().rstrip(',.;:!?)]').strip()
            bare = re.sub(r'^[a-z]+://(www\.)?', '', url).rstrip('/')
            if text.rstrip('/').endswith(bare) or not text:
                text = ''         # the text is just the address itself
            if len(text) > MAX_TEXT:
                text = text[:MAX_TEXT].rsplit(' ', 1)[0] + '...'
            f.write(f'{page} & {tex_text(text)} & \\url{{{tex_url(url)}}}\\\\\n')
        f.write('\\end{longtable}}\n')
    print(f"Links appendix: {len(rows)} web links on {last + 1} pages")


if __name__ == '__main__':
    main()
