-- Pandoc filter for the HTML and Word outputs of Case_Study_Report.Rmd (the PDF uses cover.tex instead).
--
-- 1. Title block: adds "Submitted to <professor>" (from `professor:` in the YAML header) on the line
--    above the date, where the PDF cover shows it.
-- 2. Word only, page layout:
--    - The title block and table of contents form the first section, whose first page has no page number
--      (word-reference.docx supplies the page-number footer). The report itself starts on a new page.
--    - Tables marked "landscape" by fit_kable (too wide for a portrait page) are set on landscape pages;
--      consecutive ones share the same landscape pages.
--    - \newpage becomes a page break. HTML has no pages, so it drops \newpage as before.

function Meta(meta)
  if meta.professor and meta.date then
    local date = pandoc.Inlines("Submitted to ")
    date:extend(pandoc.Inlines(meta.professor))
    date:insert(pandoc.LineBreak())
    date:extend(pandoc.Inlines(meta.date))
    meta.date = date
  end
  -- Cover picture (`cover_image:` in the YAML header), above the title; the PDF's is placed by cover.tex
  if meta.cover_image and meta.title then
    local width = FORMAT:match("docx") and "5.7in" or "100%"
    local picture = pandoc.Image({}, pandoc.utils.stringify(meta.cover_image), "",
                                 pandoc.Attr("", {}, { width = width }))
    local title = pandoc.Inlines({ picture, pandoc.LineBreak() })
    if FORMAT:match("docx") then title:insert(pandoc.LineBreak()) end -- a blank line under the picture
    title:extend(pandoc.Inlines(meta.title))
    meta.title = title
  end
  return meta
end

local page_break = '<w:p><w:r><w:br w:type="page"/></w:r></w:p>'

-- An empty paragraph that ends a section; the section gets these page settings
-- (US Letter, 1-inch margins and the page-number footer, as in word-reference.docx).
local function section_end(landscape, no_number_on_first_page)
  local size = landscape and '<w:pgSz w:w="15840" w:h="12240" w:orient="landscape"/>'
                          or '<w:pgSz w:w="12240" w:h="15840"/>'
  return pandoc.RawBlock("openxml", table.concat({
    '<w:p><w:pPr><w:sectPr>',
    '<w:footerReference w:type="default" r:id="rIdPageFooter"/>',
    size,
    '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="720" w:footer="720" w:gutter="0"/>',
    no_number_on_first_page and '<w:titlePg/>' or '',
    '</w:sectPr></w:pPr></w:p>'}))
end

local function is_landscape(block)
  return block.t == "Div" and block.classes:includes("landscape")
end

function Pandoc(doc)
  if not FORMAT:match("docx") then return doc end
  local blocks = pandoc.Blocks({ section_end(false, true) })
  local i = 1
  while i <= #doc.blocks do
    if is_landscape(doc.blocks[i]) then
      blocks:insert(section_end(false, false))
      while i <= #doc.blocks and is_landscape(doc.blocks[i]) do
        blocks:extend(doc.blocks[i].content)
        i = i + 1
      end
      blocks:insert(section_end(true, false))
    else
      blocks:insert(doc.blocks[i])
      i = i + 1
    end
  end
  doc.blocks = blocks
  return doc
end

function RawBlock(el)
  if FORMAT:match("docx") and el.format:match("tex") and el.text:match("^\\newpage%s*$") then
    return pandoc.RawBlock("openxml", page_break)
  end
end
