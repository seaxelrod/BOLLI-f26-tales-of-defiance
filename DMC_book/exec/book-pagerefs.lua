-- book-pagerefs.lua: for the front matter (book_front in make_book.sh).
-- After each link to the course site, add \bookpageref{KEY}. In the print
-- version, where links can't be clicked, that prints " (p. N)": the book
-- page the link goes to, when it goes to a piece in the book. In the PDF
-- version it prints nothing. KEY is the link's address with everything but
-- letters and digits removed; book_links.py writes the page for each KEY.
-- Runs after prefix-links.lua, so site links are full addresses.

local site = 'https://seaxelrod.github.io/BOLLI-f26-tales-of-defiance/'

function Link(el)
  -- a link to another front-matter text, [Title](#name): \bookfront{name}
  if el.target:sub(1, 1) == '#' and #el.target > 1 then
    return { el, pandoc.RawInline('latex',
      '\\bookpagereflabel{' .. el.target:sub(2) .. '}') }
  end
  if el.target:sub(1, #site) == site then
    local key = el.target:gsub('[^%w]', '')
    return { el, pandoc.RawInline('latex', '\\bookpageref{' .. key .. '}') }
  end
end
