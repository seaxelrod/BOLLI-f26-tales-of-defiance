#!/usr/bin/env python3
"""Copy the links of the course PDFs onto the pages of the book.

    book_links.py BOOK.pdf PIECES [options]

pdfpages copies how each page looks but not its links. This copies every
link annotation from the course PDFs onto the matching book pages:
  - links to pages on the course website (or the local copy at
    localhost:8000) whose PDF is in the book become links inside the book,
    to the #anchor if there is one, or to page N for #page=N
  - other web links are copied as is; relative ones become web addresses
    on the course site
  - links inside a file (contents, footnotes, cross-references) point to the
    right book page
  - links to another PDF that is also in the book become links inside the
    book
It also turns course-site links on the pages LaTeX makes itself (the
preface, introduction and so on) into links inside the book.

PIECES is the list LaTeX writes while building the book (BOOK.pieces):
one line per piece, "N|tag|fit|path.pdf|site.pdf", where N matches the
named destination "book-piece-N" on the piece's first page, fit is 1 if the
piece was shrunk to the margins (\\bookslides, or \\bookpiece[fit]), 2 if
it was moved toward the outer edge (the book's own copies), 0 otherwise, and
site.pdf (may be empty) is the course-site file the piece stands for
(\\bookpiece[site=...]): links to it go to the piece.

Options:
  --site-root DIR     the course site's root folder (default: ..)
  --site-urls "U ..." web addresses of the site (default: the GitHub Pages
                      address and http://localhost:8000/)
  --fit-width IN --fit-offset IN   placement of fit pieces, as in book_style.tex
  --shift IN          how far the book's own copies are moved (\\bookshift)
  --quiet             no report (for the first of the two copies)
  --core-refs PATH    the core references page, relative to the site root,
                      without extension, for the tag check
  --no-tag-check      skip the tag check
  --page-refs FILE    write, for each link on the pages LaTeX made (front
                      matter) that now goes inside the book, the page it
                      goes to, as \\bookpagerefdef{KEY}{page} (see
                      book-pagerefs.lua), for the print version
  --tag-checked "P .." pieces (relative to the site root, no extension)
                      whose tags are settled by hand and not checked

Needs pikepdf. Run by make_book.sh (book_print and book_pdf).
"""
import argparse
import os
import re
import sys
from urllib.parse import unquote

import pikepdf
from pikepdf import Array, Dictionary, Name, String

SITE_URLS = 'https://seaxelrod.github.io/BOLLI-f26-tales-of-defiance/ http://localhost:8000/'
SCHEME = re.compile(r'^[a-zA-Z][a-zA-Z0-9+.-]*:')

ap = argparse.ArgumentParser(description=__doc__.split('\n')[1])
ap.add_argument('book')
ap.add_argument('pieces')
ap.add_argument('--site-root', default='..')
ap.add_argument('--site-urls', default=SITE_URLS)
ap.add_argument('--fit-width', type=float, default=7.375)
ap.add_argument('--fit-offset', type=float, default=0.1875)
ap.add_argument('--shift', type=float, default=0.125)
ap.add_argument('--quiet', action='store_true')
ap.add_argument('--core-refs', default='')
ap.add_argument('--tag-checked', default='')
ap.add_argument('--no-tag-check', action='store_true')
ap.add_argument('--page-refs', default='')
opt = ap.parse_args()

site_urls = [u if u.endswith('/') else u + '/' for u in opt.site_urls.split()]
site_root = os.path.realpath(opt.site_root)
book = pikepdf.open(opt.book, allow_overwriting_input=True)
page_index = {pg.obj.objgen: i for i, pg in enumerate(book.pages)}


def named(pdf, name):
    root = pdf.Root
    if '/Names' in root and '/Dests' in root.Names:
        nt = pikepdf.NameTree(root.Names.Dests)
        if name in nt:
            return nt[name]
    if '/Dests' in root and ('/' + name) in root.Dests:
        return root.Dests[Name('/' + name)]
    return None


def book_page_of(name):
    d = named(book, name)
    if d is None:
        return None
    d = d.D if isinstance(d, Dictionary) else d
    return page_index.get(d[0].objgen)


# The pieces: realpath -> (first book page, pdf, tag, fit)
pieces, by_stem, path_of, site_alias = {}, {}, {}, {}
src_dirs, shown = {}, {}       # per piece: folder for relative links; name
for line in open(opt.pieces, encoding='utf-8'):
    f = line.rstrip('\n').split('|')
    if len(f) not in (4, 5):
        continue
    n, tag, fit, path = f[:4]
    site = f[4] if len(f) == 5 else ''
    first = book_page_of(f'book-piece-{n}')
    if first is None or not os.path.isfile(path):
        print(f'book_links: piece {n} ({path}) not found in the book', file=sys.stderr)
        continue
    rp = os.path.realpath(path)
    pdf = pikepdf.open(path)
    pieces[rp] = (first, pdf, tag, fit)
    by_stem[os.path.splitext(rp)[0]] = pieces[rp]
    path_of[id(pdf)] = rp
    src_dirs[rp], shown[rp] = os.path.dirname(rp), rp
    # a copy made by book_pieces stands for the site file at the same path
    # (build/pieces/X.pdf for ../X.pdf), whether or not site= names another
    rel = os.path.relpath(rp, os.path.realpath('build/pieces'))
    if not rel.startswith('..'):
        own = os.path.realpath(os.path.join(site_root, rel))
        by_stem[os.path.splitext(own)[0]] = pieces[rp]
        site_alias[own] = rp
        src_dirs[rp], shown[rp] = os.path.dirname(own), own
    if site:            # the site file it stands for: links to it come here
        srp = os.path.realpath(site)
        by_stem[os.path.splitext(srp)[0]] = pieces[rp]
        site_alias[srp] = rp
        src_dirs[rp], shown[rp] = os.path.dirname(srp), srp

# book pages that belong to a piece
piece_pages = set()
for first, pdf, _, _ in pieces.values():
    piece_pages.update(range(first, first + len(pdf.pages)))


def box(page):
    return [float(x) for x in page.obj.get('/CropBox', page.mediabox)]


def transform(src_page, book_index, path):
    """Same placement as pdfpages: scaled to fit (fit pieces: to the fit
    width), centered, then moved by the offset: toward the outer edge, to
    the right on right-hand (odd) pages, to the left on left-hand pages."""
    x0, y0, x1, y1 = box(src_page)
    X0, Y0, X1, Y1 = [float(x) for x in book.pages[book_index].mediabox]
    w, h, W, H = x1 - x0, y1 - y0, X1 - X0, Y1 - Y0
    fit_w, off = W, 0.0
    if pieces[path][3] == '1':
        fit_w, off = opt.fit_width * 72, opt.fit_offset * 72
    elif pieces[path][3] == '2':
        off = opt.shift * 72
    sc = min(fit_w / w, H / h)
    shift = off if (book_index + 1) % 2 == 1 else -off
    dx, dy = X0 + (W - sc * w) / 2 + shift, Y0 + (H - sc * h) / 2
    return lambda x, y: (dx + sc * (x - x0), dy + sc * (y - y0))


def resolve(pdf, dest):
    """(page index, view array) for a destination in pdf, or None."""
    if isinstance(dest, (String, Name)):
        dest = named(pdf, str(dest).lstrip('/'))
    if isinstance(dest, Dictionary) and '/D' in dest:
        dest = dest.D
    if not isinstance(dest, Array) or len(dest) == 0:
        return None
    target = dest[0]
    if isinstance(target, int):                      # GoToR uses page numbers
        idx = int(target)
    else:
        idx = next((i for i, pg in enumerate(pdf.pages)
                    if pg.obj.objgen == target.objgen), None)
    return None if idx is None else (idx, dest)


def book_dest(pdf, first, hit):
    idx, view = hit
    bp = book.pages[first + idx]
    tf = transform(pdf.pages[idx], first + idx, path_of[id(pdf)])
    kind = view[1] if len(view) > 1 else Name.Fit
    if kind == Name.XYZ and len(view) >= 4:
        left = float(view[2]) if view[2] is not None else 0.0
        top = float(view[3]) if view[3] is not None else box(pdf.pages[idx])[3]
        x, y = tf(left, top)
        # show a little above the target, so a heading just above it is in view
        y = min(y + 24, float(bp.mediabox[3]))
        return Array([bp.obj, Name.XYZ, x, y, None])
    return Array([bp.obj, Name.Fit])


PAGE_EXTS = ('', '.pdf', '.html', '.htm')


def site_target(uri, src_dir):
    """If uri is a page on the course site (absolute, or relative to
    src_dir) whose PDF is in the book: ((first page, pdf, tag, fit), anchor)."""
    for base in site_urls:
        if uri.startswith(base):
            rest, root = uri[len(base):], site_root
            break
    else:
        if SCHEME.match(uri) or uri.startswith(('#', '/')):
            return None
        rest, root = uri, src_dir
    rest, _, frag = rest.partition('#')
    rest = unquote(rest.partition('?')[0])
    if not rest or rest.endswith('/'):
        return None
    # only a page of the piece (its PDF or web page) is the piece: a link to
    # another file with the same name, e.g. the .pptx a deck came from,
    # stays a web link
    stem, ext = os.path.splitext(os.path.realpath(os.path.join(root, rest)))
    if ext.lower() not in PAGE_EXTS:
        return None
    hit = by_stem.get(stem)
    return (hit, unquote(frag)) if hit else None


def web_address(path, src_dir):
    """A relative link, as a web address on the course site."""
    full = os.path.normpath(os.path.join(src_dir, path))
    rel = os.path.relpath(full, site_root)
    if rel.startswith('..'):
        return path
    return site_urls[0] + rel.replace(os.sep, '/')


def internal_link(uri, src_dir, src_name, src_page, linked_from, no_anchor):
    """A /Dest for a course-site link whose page is in the book, or None."""
    t = site_target(uri, src_dir)
    if not t:
        return None
    (t_first, t_pdf, _, _), frag = t
    pm = re.fullmatch(r'page=(\d+)', frag)
    if pm and 1 <= int(pm.group(1)) <= len(t_pdf.pages):
        # #page=N (the PDF open parameter): page N of the piece, for PDFs
        # with no named anchors, e.g. the PowerPoint exports
        hit = (int(pm.group(1)) - 1, Array([0, Name.Fit]))
    else:
        hit = resolve(t_pdf, String(frag)) if frag else None
    if frag and hit is None:
        no_anchor.setdefault(uri, {}).setdefault(src_name, set()).add(src_page)
    linked_from.setdefault(path_of[id(t_pdf)], set()).add(src_name)
    return book_dest(t_pdf, t_first, hit or (0, Array([0, Name.Fit])))


def add_annot(bp, new):
    if '/Annots' not in bp.obj:
        bp.obj.Annots = book.make_indirect(Array())
    bp.obj.Annots.append(book.make_indirect(new))


copied = internal = 0
page_refs = {}          # key -> page label, for links in the front matter
linked_from = {}        # realpath -> set of realpaths of pieces linking to it
no_anchor = {}          # URL -> {source -> set of pages}

# 1. links of the course PDFs
for rp, (first, s, tag, fit) in pieces.items():
    src_dir = src_dirs[rp]
    for i, sp in enumerate(s.pages):
        bp = book.pages[first + i]
        tf = transform(sp, first + i, rp)
        for a in sp.obj.get('/Annots', []):
            if a.get('/Subtype') != Name.Link or '/Rect' not in a:
                continue
            new = Dictionary(Type=Name.Annot, Subtype=Name.Link, Border=Array([0, 0, 0]))
            act = a.get('/A')
            if '/Dest' in a or (act is not None and act.get('/S') == Name.GoTo):
                hit = resolve(s, a.Dest if '/Dest' in a else act.D)
                if hit is None:
                    continue
                new.Dest = book_dest(s, first, hit)
            elif act is not None and act.get('/S') == Name.URI:
                uri = str(act.URI)
                d = internal_link(uri, src_dir, rp, i + 1, linked_from, no_anchor)
                if d is not None:
                    new.Dest = d
                    internal += 1
                else:
                    if not SCHEME.match(uri) and not uri.startswith(('#', '/')):
                        path, _, frag = uri.partition('#')
                        uri = web_address(path, src_dir) + ('#' + frag if frag else '')
                    new.A = Dictionary(S=Name.URI, URI=String(uri))
            elif act is not None and act.get('/S') in (Name.GoToR, Name.Launch):
                f = act.get('/F')
                if isinstance(f, Dictionary):
                    f = f.get('/UF', f.get('/F'))
                if f is None:
                    continue
                target = os.path.realpath(os.path.join(src_dir, str(f)))
                target = site_alias.get(target, target)
                if target in pieces:                  # that PDF is in the book
                    t_first, t_pdf, _, _ = pieces[target]
                    d = act.get('/D', Array([0, Name.Fit]))
                    hit = resolve(t_pdf, d) or (0, Array([0, Name.Fit]))
                    new.Dest = book_dest(t_pdf, t_first, hit)
                    linked_from.setdefault(target, set()).add(rp)
                else:
                    new.A = Dictionary(S=Name.URI,
                                       URI=String(web_address(str(f), src_dir)))
            else:
                continue
            x0, y0, x1, y1 = [float(v) for v in a.Rect]
            (X0, Y0), (X1, Y1) = tf(x0, y0), tf(x1, y1)
            new.Rect = Array([X0, Y0, X1, Y1])
            add_annot(bp, new)
            copied += 1

# 2. links on the pages LaTeX made (front matter texts, appendix): course-site
#    links to pieces in the book become internal; relative links are taken
#    as relative to the site root, as on the website.
for i, bp in enumerate(book.pages):
    if i in piece_pages:
        continue
    for a in bp.obj.get('/Annots', []):
        act = a.get('/A')
        if a.get('/Subtype') != Name.Link or act is None or act.get('/S') != Name.URI:
            continue
        uri = str(act.URI)
        d = internal_link(uri, site_root, 'front', book.pages[i].label or i + 1, linked_from, no_anchor)
        if d is not None:
            del a['/A']
            a.Dest = d
            internal += 1
            target = page_index.get(d[0].objgen)
            if target is not None:
                page_refs[re.sub(r'[^A-Za-z0-9]', '', uri)] = \
                    book.pages[target].label or str(target + 1)
        elif not SCHEME.match(uri) and not uri.startswith(('#', '/')):
            path, _, frag = uri.partition('#')
            act.URI = String(web_address(path, site_root) + ('#' + frag if frag else ''))

book.save(opt.book)
if opt.page_refs:
    with open(opt.page_refs, 'w', encoding='utf-8') as f:
        f.write('% Written by book_links.py: pages that links in the front matter go to\n')
        for key, label in sorted(page_refs.items()):
            f.write(f'\\bookpagerefdef{{{key}}}{{{label}}}\n')
if opt.quiet:
    sys.exit(0)


def name(path):
    if path == 'front':
        return 'front matter'
    return os.path.splitext(os.path.relpath(shown.get(path, path), site_root))[0]


print(f"Copied {copied} links; {internal} course-site links now point inside the book")
if no_anchor:
    print(f"{len(no_anchor)} anchors not found in their PDF "
          "(those links go to the file's first page):")
    for url in sorted(no_anchor):
        base = url
        for b in site_urls:
            if url.startswith(b):
                base = url[len(b):]
        where = "; ".join(f"{name(src)} p.{','.join(map(str, sorted(pg)))}"
                          for src, pg in no_anchor[url].items())
        print(f"  {base}\n      from {where}")

if opt.no_tag_check:
    sys.exit(0)

# Check the tags against the links between pieces:
#   reference  exactly the pieces the core references page links to (the
#              course-wide and weekly references pages)
#   extra      should not be linked from a core (assigned), presentation or
#              optional piece: that suggests it came up in class (class?)
# class pieces (mentioned in class) can't be checked from links.
CORE = os.path.join(site_root, opt.core_refs) if opt.core_refs else None
if CORE:
    core_file = next((CORE + ext for ext in ('.md', '.html') if os.path.isfile(CORE + ext)), None)
    if core_file:
        text = open(core_file, encoding='utf-8', errors='replace').read()
        targets = re.findall(r'\]\(\s*<?([^)\s>]+)', text) + re.findall(r'href="([^"]+)"', text) \
            + re.findall(r'<(https?://[^>\s]+)>', text)
        for t in targets:
            hit = site_target(t, os.path.dirname(core_file))
            if hit:
                linked_from.setdefault(path_of[id(hit[0][1])], set()).add(CORE)
    else:
        print(f"(core references page {opt.core_refs}.md not found; its links are not counted)")


def in_class(q):
    """Is q a piece the class used (core, presentation, optional), whose
    links suggest the target came up in class?"""
    return q in pieces and pieces[q][2] in ('core', 'presentation', 'optional')


checked = {os.path.realpath(os.path.join(site_root, c)) + '.pdf'
           for c in opt.tag_checked.split() if c}
warnings = []
for path, (_, _, tag, _) in pieces.items():
    if shown[path] in checked or path in checked:
        continue
    froms = linked_from.get(path, set())
    on_core = CORE in froms
    srcs_in = sorted(q for q in froms if q != path and in_class(q))
    via = ", ".join(name(q) for q in srcs_in[:3]) + (" ..." if len(srcs_in) > 3 else "")
    if tag == 'reference' and CORE and not on_core:
        warnings.append(f"{name(path)} is reference, but the core references page "
                        "doesn't link to it")
    elif tag != 'reference' and on_core:
        warnings.append(f"{name(path)} is {tag}, but the core references page links "
                        "to it  (reference?)")
    elif tag == 'extra' and srcs_in:
        warnings.append(f"{name(path)} is extra, but is linked from {via}  (class?)")
if warnings:
    print(f"{len(warnings)} tags to check:")
    for w in sorted(warnings):
        print("  " + w)
