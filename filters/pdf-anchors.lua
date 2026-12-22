-- pdf-anchors.lua: give every heading, span and div that has an id a PDF
-- "named destination" with the same name, so a link to file.html#id can
-- find #id in file.pdf (make_book.sh uses this to link inside the book).
--
-- Pandoc 3.1.7 and later write only \phantomsection\label{id} for these.
-- LaTeX uses that for the document's own cross-references, but it doesn't
-- create a PDF destination called "id", so links from other PDFs can't
-- find it. This filter adds \hypertarget{id}{}, which does.
--
-- Usage:  pandoc --lua-filter=pdf-anchors.lua file.md -o file.pdf
-- Only acts on LaTeX/PDF output; Beamer and HTML are left alone.

if FORMAT ~= 'latex' then
  return {}
end

local function target(id)
  return '\\hypertarget{' .. id .. '}{}'
end

-- After the heading (not inside it), so the anchor doesn't end up in the
-- table of contents or bookmarks, and the spacing doesn't change.
function Header(h)
  if h.identifier == '' then return nil end
  return { h, pandoc.RawBlock('latex', target(h.identifier)) }
end

function Span(s)
  if s.identifier == '' then return nil end
  s.content:insert(1, pandoc.RawInline('latex', '\\protect' .. target(s.identifier)))
  return s
end

function Div(d)
  if d.identifier == '' then return nil end
  d.content:insert(1, pandoc.RawBlock('latex', target(d.identifier)))
  return d
end
