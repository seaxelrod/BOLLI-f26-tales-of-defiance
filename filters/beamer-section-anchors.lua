-- beamer-section-anchors.lua: give each section of a Beamer deck a PDF
-- anchor on its section title page, named like the section's heading
-- (e.g. "# Introspection about the Course" -> #introspection-about-the-course),
-- so a link to deck.pdf#introspection-about-the-course (or from another
-- PDF, or inside the course book) lands on that title page.
--
-- Pandoc already gives each slide an anchor, but writes the section's own
-- anchor outside any frame, where Beamer drops it. This filter puts an
-- anchor in the section title instead: it is placed where the title is
-- typeset (the section page), and is left out of PDF bookmarks.
--
-- Usage:  pandoc -t beamer --lua-filter=beamer-section-anchors.lua deck.md
-- Only acts on Beamer output; other formats are left alone.
-- Assumes sections are level-1 headings (pandoc's default slide level 2).

if FORMAT ~= 'beamer' then
  return {}
end

function Header(h)
  if h.level == 1 and h.identifier ~= '' then
    h.content:insert(1, pandoc.RawInline('latex',
      '\\texorpdfstring{\\protect\\hypertarget{' .. h.identifier .. '}{}}{}'))
    return h
  end
end
