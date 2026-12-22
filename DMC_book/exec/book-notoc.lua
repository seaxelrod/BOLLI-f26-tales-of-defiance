-- book-notoc.lua: for the book's copies of the course pieces (book_pieces in
-- make_book.sh): no table of contents, even if the file's YAML header asks
-- for one. Its page numbers would be the piece's own, not the book's.
function Meta(m)
  m.toc = false
  m['table-of-contents'] = false
  return m
end
