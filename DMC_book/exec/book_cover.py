#!/usr/bin/env python3
"""Make the KDP paperback cover (back, spine, and front as one PDF page).

    book_cover.py --interior DMC_book.pdf --out DMC_book_cover.pdf [options]

make_book.sh runs this from git_make_cover, passing the settings at the top
of make_book.sh. The layout follows Amazon KDP's paperback cover rules:

    cover width  = bleed + trim width + spine + trim width + bleed
    cover height = bleed + trim height + bleed
    spine        = interior page count x paper thickness per page
    bleed        = 0.125 in on every outside edge

Text is kept at least --safe inches inside the trim edges, and a 2 x 1.2 in
area at the lower right of the back cover is left clear for the barcode KDP
adds. The page count comes from the interior PDF, so rebuild the cover
whenever the page count changes.

Needs pdflatex (with tikz), pandoc, and Pillow (installed with pikepdf).
"""
import argparse
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image
import pikepdf


def flatten(src, dst):
    """Save an RGB copy with any transparency flattened onto white
    (KDP asks for flattened covers); returns (width, height) in pixels."""
    im = Image.open(src)
    if im.mode in ('RGBA', 'LA') or (im.mode == 'P' and 'transparency' in im.info):
        im = im.convert('RGBA')
        bg = Image.new('RGB', im.size, 'white')
        bg.paste(im, mask=im.split()[-1])
        im = bg
    else:
        im = im.convert('RGB')
    im.save(dst, quality=95)
    return im.size


def tex_escape(s):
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


def markdown_to_latex(md):
    return subprocess.run(['pandoc', '-f', 'markdown', '-t', 'latex', '--wrap=none'],
                          input=md, capture_output=True, text=True, check=True).stdout


def main():
    a = argparse.ArgumentParser(description='Make a KDP paperback cover PDF.')
    a.add_argument('--interior', required=True, help='the interior PDF, for its page count')
    a.add_argument('--out', required=True)
    a.add_argument('--title', required=True, help='" | " marks a line break on the front')
    a.add_argument('--subtitle', default='')
    a.add_argument('--author', default='')
    a.add_argument('--front-image', required=True)
    a.add_argument('--back-image', default='')
    a.add_argument('--blurb', default='', help='back cover text, markdown')
    a.add_argument('--keywords', default='', help='lines for the bottom band, one per line')
    a.add_argument('--trim', default='8.5x11', help='trim width x height, inches')
    a.add_argument('--paper', type=float, default=0.002252,
                   help='inches per page: 0.002252 white or standard color, 0.0025 cream, '
                        '0.002347 premium color')
    a.add_argument('--bleed', type=float, default=0.125)
    a.add_argument('--safe', type=float, default=0.5,
                   help='keep text this far inside the trim (KDP minimum 0.25)')
    a.add_argument('--front-color', default='F6EEDC')
    a.add_argument('--title-color', default='5A3E1B')
    a.add_argument('--back-top-color', default='F6EEDC')
    a.add_argument('--blurb-color', default='5A3E1B')
    a.add_argument('--band-color', default='5A3E1B')
    a.add_argument('--keywords-color', default='E8C08A')
    a.add_argument('--spine-color', default='2E4A33')
    a.add_argument('--spine-text-color', default='FFFFFF')
    a.add_argument('--panels', default='',
                   help='folder to also write the front and back covers to, trimmed '
                        '(front_cover.pdf, back_cover.pdf), for the PDF version of the book')
    a.add_argument('--show-guides', action='store_true',
                   help='draw trim, spine, safe-area and barcode outlines (for checking only)')
    o = a.parse_args()

    pages = len(pikepdf.open(o.interior).pages)
    W, H = (float(x) for x in o.trim.lower().split('x'))
    B, S = o.bleed, o.safe
    spine = pages * o.paper
    TW, TH = 2 * B + 2 * W + spine, H + 2 * B
    x_spine, x_front = B + W, B + W + spine
    spine_text = pages > 79           # KDP prints spine text only above 79 pages

    work = tempfile.mkdtemp()
    try:
        fw, fh = flatten(o.front_image, os.path.join(work, 'front.png'))
        if o.back_image:
            bw, bh = flatten(o.back_image, os.path.join(work, 'back.png'))

        title_lines = [tex_escape(t.strip()) for t in o.title.split(' | ')]
        title_plain = ' '.join(t.strip() for t in o.title.split(' | '))
        blurb = markdown_to_latex(o.blurb) if o.blurb.strip() else ''
        keywords = r'\\'.join(tex_escape(k) for k in o.keywords.splitlines() if k.strip())

        # --- back cover: top band (blurb), image, bottom band (keywords, barcode)
        # The image runs the full width, into the left bleed, if it fits
        # between the text band and a bottom band at least 2 in tall (room for
        # the barcode). A taller image is scaled down, keeping its shape, and
        # centered on the back-top color: if that color matches the image's
        # own background, the image blends in.
        top_band = 3.4                              # height from the top edge, incl. bleed
        img_top = TH - top_band
        img_x, img_w = 0.0, B + W
        img_h = img_w * bh / bw if o.back_image else 0
        if img_h > img_top - 2.0:
            img_h = img_top - 2.0
            img_w = img_h * bw / bh
            img_x = B + (W - img_w) / 2
        band_top = img_top - img_h
        barcode = (B + W - 0.25 - 2.0, B + 0.25, B + W - 0.25, B + 0.25 + 1.2)

        # --- spine text size: fits the spine with KDP's 0.0625 in margins
        spine_pt = min(16.0, max(6.0, (spine - 0.125) * 72 * 0.62))

        # --- front image width inside the safe margins
        front_img_w = W - 2 * S
        tex = rf'''\RequirePackage{{fix-cm}}   % lets the fallback font scale to any size
\documentclass{{article}}
\usepackage[paperwidth={TW:.4f}in,paperheight={TH:.4f}in,margin=0pt]{{geometry}}
\IfFileExists{{tgpagella.sty}}{{\usepackage[T1]{{fontenc}}\usepackage{{tgpagella}}}}{{}}
\usepackage{{graphicx,tikz,xcolor}}
\usepackage[hidelinks]{{hyperref}}
\hypersetup{{pdftitle={{{tex_escape(title_plain)} (cover)}},pdfauthor={{{tex_escape(o.author)}}}}}
\definecolor{{frontbg}}{{HTML}}{{{o.front_color}}}
\definecolor{{titlec}}{{HTML}}{{{o.title_color}}}
\definecolor{{backtop}}{{HTML}}{{{o.back_top_color}}}
\definecolor{{blurbc}}{{HTML}}{{{o.blurb_color}}}
\definecolor{{band}}{{HTML}}{{{o.band_color}}}
\definecolor{{keyc}}{{HTML}}{{{o.keywords_color}}}
\definecolor{{spinec}}{{HTML}}{{{o.spine_color}}}
\definecolor{{spinetext}}{{HTML}}{{{o.spine_text_color}}}
\pagestyle{{empty}}
\setlength{{\parindent}}{{0pt}}
\begin{{document}}
\begin{{tikzpicture}}[remember picture,overlay,x=1in,y=1in,shift={{(current page.south west)}}]
% ---------------- back cover
\fill[backtop] (0,{band_top:.4f}) rectangle ({x_spine:.4f},{TH:.4f});
\fill[band] (0,0) rectangle ({x_spine:.4f},{band_top:.4f});
'''
        if o.back_image:
            tex += rf'''\node[anchor=north west,inner sep=0] at ({img_x:.4f},{img_top:.4f})
  {{\includegraphics[width={img_w:.4f}in,height={img_h:.4f}in]{{{work}/back.png}}}};
'''
        if blurb:
            tex += rf'''\node[anchor=north west,inner sep=0,text width={W - 2 * S:.4f}in,align=left]
  at ({B + S:.4f},{TH - B - S:.4f})
  {{\color{{blurbc}}\bfseries\large\hyphenpenalty=10000\exhyphenpenalty=10000\setlength{{\parskip}}{{0.5em}}{blurb}}};
'''
        if keywords:
            tex += rf'''\node[anchor=west,inner sep=0,text width={barcode[0] - (B + S) - 0.2:.4f}in,align=left]
  at ({B + S:.4f},{(B + band_top) / 2 + 0.1:.4f})
  {{\color{{keyc}}\Large {keywords}}};
'''
        tex += rf'''% ---------------- spine
\fill[spinec] ({x_spine:.4f},0) rectangle ({x_front:.4f},{TH:.4f});
'''
        if spine_text:
            tex += rf'''\node[anchor=west,rotate=-90,inner sep=0] at ({x_spine + spine / 2:.4f},{TH - B - S:.4f})
  {{\color{{spinetext}}\fontsize{{{spine_pt:.1f}}}{{{spine_pt * 1.2:.1f}}}\selectfont\bfseries {tex_escape(title_plain)}}};
\node[anchor=east,rotate=-90,inner sep=0] at ({x_spine + spine / 2:.4f},{B + S:.4f})
  {{\color{{spinetext}}\fontsize{{{spine_pt * 0.85:.1f}}}{{{spine_pt:.1f}}}\selectfont {tex_escape(o.author)}}};
'''
        tex += rf'''% ---------------- front cover
\fill[frontbg] ({x_front:.4f},0) rectangle ({TW:.4f},{TH:.4f});
\node[anchor=north,inner sep=0,text width={front_img_w:.4f}in,align=center]
  at ({x_front + W / 2:.4f},{TH - B - S - 0.3:.4f}) {{%
  {{\color{{titlec}}\rule{{\linewidth}}{{1.5pt}}\par}}\vspace{{0.4in}}
  {{\fontsize{{32}}{{42}}\selectfont\bfseries\spaceskip=0.3em\relax\color{{titlec}} {r'\\'.join(title_lines)}\par}}
  \vspace{{0.35in}}
  {{\LARGE\itshape {tex_escape(o.subtitle)}\par}}
  \vspace{{0.35in}}
  {{\color{{titlec}}\rule{{\linewidth}}{{1.5pt}}\par}}
  \vspace{{0.55in}}
  \includegraphics[width=\linewidth]{{{work}/front.png}}\par}};
\node[anchor=south,inner sep=0] at ({x_front + W / 2:.4f},{B + S + 0.4:.4f})
  {{\fontsize{{26}}{{32}}\selectfont {tex_escape(o.author)}}};
'''
        if o.show_guides:
            tex += rf'''% ---------------- guides (not for printing)
\draw[red,thin] ({B},{B}) rectangle ({TW - B:.4f},{TH - B:.4f});
\draw[red,thin] ({x_spine:.4f},0) -- ({x_spine:.4f},{TH:.4f}) ({x_front:.4f},0) -- ({x_front:.4f},{TH:.4f});
\draw[blue,dashed,thin] ({B + S:.4f},{B + S:.4f}) rectangle ({x_spine - S:.4f},{TH - B - S:.4f});
\draw[blue,dashed,thin] ({x_front + S:.4f},{B + S:.4f}) rectangle ({TW - B - S:.4f},{TH - B - S:.4f});
\fill[white] ({barcode[0]:.4f},{barcode[1]:.4f}) rectangle ({barcode[2]:.4f},{barcode[3]:.4f});
\node[black,font=\small] at ({(barcode[0] + barcode[2]) / 2:.4f},{(barcode[1] + barcode[3]) / 2:.4f}) {{barcode}};
'''
        tex += r'''\end{tikzpicture}
\null
\end{document}
'''
        with open(os.path.join(work, 'cover.tex'), 'w') as f:
            f.write(tex)
        for _ in range(2):    # remember picture needs two runs
            r = subprocess.run(['pdflatex', '-interaction=nonstopmode', '-halt-on-error',
                                'cover.tex'], cwd=work, capture_output=True, text=True)
            if r.returncode != 0:
                shutil.copy(os.path.join(work, 'cover.log'), o.out + '.log')
                sys.exit(f"book_cover.py: pdflatex failed, see {o.out}.log")
        shutil.copy(os.path.join(work, 'cover.pdf'), o.out)
        if o.panels and not o.show_guides:
            os.makedirs(o.panels, exist_ok=True)
            for name, x in (('front_cover.pdf', x_front), ('back_cover.pdf', B)):
                # the cover page, cut down to one trimmed panel
                src = pikepdf.open(os.path.join(work, 'cover.pdf'))
                pg = src.pages[0]
                pg.mediabox = pikepdf.Array([x * 72, B * 72, (x + W) * 72, (B + H) * 72])
                for k in ('/CropBox', '/BleedBox', '/TrimBox', '/ArtBox'):
                    if k in pg.obj:
                        del pg.obj[k]
                src.save(os.path.join(o.panels, name))
    finally:
        shutil.rmtree(work, ignore_errors=True)

    print(f"Wrote {o.out}: {pages} interior pages, spine {spine:.3f} in, "
          f"cover {TW:.3f} x {TH:.3f} in"
          + ("" if spine_text else " (no spine text: KDP needs more than 79 pages)"))


if __name__ == '__main__':
    main()
