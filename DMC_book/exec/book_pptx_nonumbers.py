#!/usr/bin/env python3
"""Make a copy of a PowerPoint deck for the book, without slide numbers.

    book_pptx_nonumbers.py IN.pptx OUT.pptx

In the copy:
  - every slide number box (the "Slide Number" placeholder) is removed;
  - every text box whose whole text is slide or page references, such as
    "Slides 3-4", "Slide 12" or "Slides 7-11, PDF 8-12", is removed (the agenda column on the
    "What we'll cover" slide), since those numbers mean nothing in the book.
IN.pptx is not changed. Prints what it removed. Then open OUT.pptx in
PowerPoint and save it as PDF (see make_book.sh, book_week1).

Needs python-pptx (pip install python-pptx).
"""
import re
import sys

from pptx import Presentation
from pptx.enum.shapes import PP_PLACEHOLDER

# "Slides 3-4", "Slide 12", "Slides 3-4, PDF 3-5", "Slides 7-11, PDF 8--12"
REF = r'(Slides?|PDF|pages?)\s+\d+(\s*[-–—]+\s*(\d+|end))?'
SLIDE_REF = re.compile(rf'^\s*{REF}(\s*[,;]\s*{REF})*\s*$', re.I)

if len(sys.argv) != 3:
    sys.exit(__doc__)
src, out = sys.argv[1:]
deck = Presentation(src)
numbers = refs = 0
for n, slide in enumerate(deck.slides, 1):
    for sh in list(slide.shapes):
        if sh.is_placeholder and sh.placeholder_format.type == PP_PLACEHOLDER.SLIDE_NUMBER:
            sh._element.getparent().remove(sh._element)
            numbers += 1
        elif sh.has_text_frame and SLIDE_REF.match(sh.text_frame.text):
            print(f'  slide {n}: removed "{sh.text_frame.text.strip()}"')
            sh._element.getparent().remove(sh._element)
            refs += 1
deck.save(out)
print(f'Wrote {out}: removed {numbers} slide numbers and {refs} slide references')
