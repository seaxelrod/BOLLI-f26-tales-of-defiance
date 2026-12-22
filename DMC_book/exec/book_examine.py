#!/usr/bin/env python3
"""How much of the book was written with AI help.

    book_examine.py BUILD/JOB.pieces [--site-root ..] [--words "Claude Gemini"]
                    [--list] [--titles] [--body DMC_book_body.tex]
                    [--tex FILE]

For each piece in the book (from the list LaTeX writes, BUILD/JOB.pieces),
finds its markdown source on the course site and looks for the words
(default: Claude, Gemini) in its YAML header (the block between the first
two "---" lines), e.g. author: "Scott, assisted by Claude Anthropicson".
Prints, for the tags core, optional, class and extra, how many pieces and
pages have such a header, and their share of the total. Pieces with no
markdown (the PowerPoint decks) and the other tags are left out. Pages are
the piece's pages in the book.

With --tex FILE, also writes the same counts and list as LaTeX, for the
book's "AI Assistance in This Book" page (front/ai_assistance.tex); the
book build runs it after its first LaTeX pass.

Run by book_examine (book_examine.sh), after book_print. Needs pikepdf.
"""
import argparse
import os
import re
import sys

import pikepdf

TAGS = ['core', 'optional', 'class', 'extra']

ap = argparse.ArgumentParser()
ap.add_argument('pieces')
ap.add_argument('--site-root', default='..')
ap.add_argument('--words', default='Claude Gemini')
ap.add_argument('--list', action='store_true', help='list the pieces found')
ap.add_argument('--titles', action='store_true',
                help='list the pieces found by their titles in the book')
ap.add_argument('--body', default='DMC_book_body.tex',
                help='the book body, for the titles')
ap.add_argument('--tex', help='also write the counts and list as LaTeX to TEX')
opt = ap.parse_args()

site_root = os.path.realpath(opt.site_root)
words = opt.words.split()
word_re = re.compile(r'\b(' + '|'.join(map(re.escape, words)) + r')\b')


def source_md(path):
    """The markdown source of a piece: build/pieces/X.pdf or ../X.pdf ->
    site X.md (X_handout -> X)."""
    rp = os.path.realpath(path)
    rel = os.path.relpath(rp, os.path.realpath('build/pieces'))
    if rel.startswith('..'):
        rel = os.path.relpath(rp, site_root)
    stem = os.path.splitext(rel)[0]
    for s in (stem, re.sub(r'_handout$', '', stem)):
        md = os.path.join(site_root, s + '.md')
        if os.path.isfile(md):
            return md
    return None


def yaml_header(md):
    lines = open(md, encoding='utf-8', errors='replace').read().split('\n')
    if not lines or lines[0].strip() != '---':
        return ''
    for i, line in enumerate(lines[1:], 1):
        if line.strip() in ('---', '...'):
            return '\n'.join(lines[1:i])
    return ''


def plain(t):
    """A LaTeX title made plain."""
    t = re.sub(r'\\emph\{([^{}]*)\}', r'\1', t)
    return t.replace("``", '"').replace("''", '"').replace('\\&', '&').replace('--', '–').strip()


def read_body(body):
    """({site path stem: title}, {site path stem: part}) from the body:
    the \\bookpiece titles, and the \\bookpart (its short form, the first
    argument, if given) each piece is in."""
    if not os.path.isfile(body):
        return {}, {}
    text = ''.join(l for l in open(body, encoding='utf-8')
                   if not l.lstrip().startswith('%'))
    text = re.sub(r'\}\s*\n\s*\{', '}{', text)
    opt_ = r'(?:\[((?:[^\[\]{}]|\{[^{}]*\})*)\])?'
    arg = r'\{((?:[^{}]|\{[^{}]*\})*)\}'
    pat = (r'\\bookpart\s*' + opt_ + r'\s*' + arg +
           r'|\\bookpiece\s*' + opt_ + r'\s*' + arg + r'\s*' + arg + r'\s*' + arg +
           r'|\\bookslides\s*' + opt_ + r'\s*' + arg + r'\s*' + arg)
    titles, parts, raw, part = {}, {}, {}, ''
    for m in re.finditer(pat, text):
        g = m.groups()
        if m.group(0).startswith('\\bookpart'):
            part = plain(g[0] or g[1])
            continue
        if m.group(0).startswith('\\bookpiece'):
            path, title = g[4], g[5]
        else:
            path, title = g[7], g[8]
        key = os.path.splitext(os.path.realpath(path))[0]
        titles[key], parts[key], raw[key] = plain(title), part, title
    return titles, parts, raw


titles, parts, raw_titles = read_body(opt.body)


def body_key(path):
    """The body's path for a piece (build/pieces/X.pdf -> ../X)."""
    rp = os.path.realpath(path)
    rel = os.path.relpath(rp, os.path.realpath('build/pieces'))
    site = os.path.join(site_root, rel) if not rel.startswith('..') else rp
    return os.path.splitext(site)[0]


def title_of(path, md):
    t = titles.get(body_key(path))
    if t:
        return t
    m = re.search(r'^title:\s*"?(.*?)"?\s*$', yaml_header(md), re.M)
    return m.group(1) if m else os.path.relpath(md, site_root)


def tex_escape(t):
    return re.sub(r'([&%$#_{}])', r'\\\1', t).replace('~', r'\textasciitilde{}')


def tex_title(path, md):
    """The title as LaTeX: the body's own, or the YAML title escaped."""
    t = raw_titles.get(body_key(path))
    return t if t else tex_escape(title_of(path, md))


rows = {t: [0, 0, 0, 0] for t in TAGS}      # pieces, ai pieces, pages, ai pages
found, no_md = [], []
for line in open(opt.pieces, encoding='utf-8'):
    f = line.rstrip('\n').split('|')
    if len(f) < 4 or f[1] not in TAGS:
        continue
    tag, path = f[1], f[3]
    pages = len(pikepdf.open(path).pages)
    md = source_md(path)
    if md is None:
        no_md.append(path)
        continue
    m = word_re.findall(yaml_header(md))
    r = rows[tag]
    r[0] += 1
    r[2] += pages
    if m:
        r[1] += 1
        r[3] += pages
        shown = title_of(path, md) if opt.titles else os.path.relpath(md, site_root)
        found.append((parts.get(body_key(path), ''), tag, shown, pages, sorted(set(m)),
                      tex_title(path, md)))


def pct(a, b):
    return f'{100 * a / b:5.1f}%' if b else '    -'


print(f"Pieces and pages with {' or '.join(words)} in the YAML header")
fmt = '{:<10} {:>7} {:>7} {:>7}   {:>7} {:>7} {:>7}'
print(fmt.format('', 'Pieces', 'AI', 'Share', 'Pages', 'AI', 'Share'))
tot = [0, 0, 0, 0]
for t in TAGS:
    r = rows[t]
    tot = [a + b for a, b in zip(tot, r)]
    print(fmt.format(t.capitalize(), r[0], r[1], pct(r[1], r[0]), r[2], r[3], pct(r[3], r[2])))
print(fmt.format('Total', tot[0], tot[1], pct(tot[1], tot[0]), tot[2], tot[3], pct(tot[3], tot[2])))
if no_md:
    print(f"(left out, no markdown source: {', '.join(os.path.relpath(p) for p in no_md)})")
if opt.list or opt.titles:
    last = None
    for part, tag, shown, pages, m, _ in found:
        if part != last:
            print(f"\n{part or '(part not found in the body)'}")
            last = part
        print(f"  {tag:<9} {pages:>3} pp  {shown}  ({', '.join(m)})")


def tex_pct(a, b):
    return f'{round(100 * a / b)}\\%' if b else '--'


if opt.tex:
    out = ['% Made by exec/book_examine.py --tex; do not edit.',
           '\\begin{center}', '\\begin{tabular}{lrrrrrr}',
           ' & \\multicolumn{3}{c}{\\textbf{Pieces}} & \\multicolumn{3}{c}{\\textbf{Pages}}\\\\',
           '\\textbf{Tag} & All & AI & Share & All & AI & Share\\\\ \\hline']
    for t in TAGS:
        r = rows[t]
        out.append(f'{t.capitalize()} & {r[0]} & {r[1]} & {tex_pct(r[1], r[0])}'
                   f' & {r[2]} & {r[3]} & {tex_pct(r[3], r[2])}\\\\')
    out.append('\\hline')
    out.append(f'Total & {tot[0]} & {tot[1]} & {tex_pct(tot[1], tot[0])}'
               f' & {tot[2]} & {tot[3]} & {tex_pct(tot[3], tot[2])}\\\\')
    out += ['\\end{tabular}', '\\end{center}', '',
            '\\begingroup\\small',
            '\\noindent\\begin{tabular}{@{}lrp{0.6\\textwidth}l@{}}',
            '\\textbf{Tag} & \\textbf{Pages} & \\textbf{Title} & \\textbf{With}\\\\']
    last = None
    for part, tag, shown, pages, m, tt in found:
        if part != last:
            out.append(f'\\multicolumn{{4}}{{@{{}}l}}{{\\rule{{0pt}}{{2.6ex}}\\textit{{{tex_escape(part) or "?"}}}}}\\\\')
            last = part
        out.append(f'\\quad {tag} & {pages} & {tt} & {", ".join(m)}\\\\')
    out += ['\\end{tabular}', '\\par\\endgroup']
    with open(opt.tex, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out) + '\n')
