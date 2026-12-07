-- Automatic references to numbered tables and figures, the same in the PDF, HTML and Word versions.
--
-- The text refers to a table or figure by its position instead of by a number typed in by hand:
--
--   {{tbl:next}}   the next table after this point        "Table 7"
--   {{tbl:next2}}  the next two tables                    "Tables 7 and 8"
--   {{tbl:next3}}  the next three tables                  "Tables 7 to 9"
--   {{tbl:prev}}   the table just above this point        "Table 6"
--   {{fig:next}}, {{fig:next2}}, {{fig:prev}}, {{fig:prev2}}  work the same way for figures
--   {{fig:back2}}  the single figure before the last one   "Figure 5" when the last figure is Figure 6
--                  (back1 is the same as prev; {{tbl:back2}} works for tables)
--
-- The filter walks the document in reading order and counts the captioned tables and figures it passes, exactly as
-- the three outputs number them: Word and the PDF through their own counters, the HTML through the CSS counters in
-- the header of Case_Study_Report.Rmd. Counted are
--   * tables pandoc writes itself (a "Table:" caption in the text, and every table in the Word version),
--   * the HTML and LaTeX tables that fit_kable() writes as raw blocks (one <caption>, or one \caption{}, each),
--   * figures with a caption (a lone image in its own paragraph, as the chunks produce, or the raw
--     <p class="caption"> block that knitr writes for HTML).
-- A token is replaced by the number of the table or figure it points to. Because the numbers come from the
-- document itself, adding, removing or moving a table or figure renumbers every reference. A token that points to
-- nothing (no table follows, say) is left in place and reported on the console.

local tables, figures = 0, 0
local needed = { tbl = 0, fig = 0 }   -- the highest number a "next" reference has pointed to, checked at the end

local function occurrences(text, needle)
  local n, from = 0, 1
  while true do
    local a, b = text:find(needle, from, true)
    if not a then return n end
    n = n + 1
    from = b + 1
  end
end

local function count_raw(el)
  local format = el.format
  if format == 'html' then
    tables  = tables  + occurrences(el.text, '<caption')
    figures = figures + occurrences(el.text, 'class="caption"')
  elseif format == 'tex' or format == 'latex' then
    tables = tables + occurrences(el.text, '\\caption{')
  end
end

local function name(kind, n)
  local word = (kind == 'tbl') and 'Table' or 'Figure'
  return (n == 1) and word or (word .. 's')
end

local function reference(kind, direction, n)
  local counted = (kind == 'tbl') and tables or figures
  if direction == 'back' then
    -- the single table or figure n places back: {{fig:back2}} is the one before the last
    local which = counted - n + 1
    if which < 1 then return nil end
    return string.format('%s %d', name(kind, 1), which)
  end
  local first = (direction == 'next') and (counted + 1) or (counted - n + 1)
  if first < 1 then return nil end
  if direction == 'next' then needed[kind] = math.max(needed[kind], first + n - 1) end
  if n == 1 then return string.format('%s %d', name(kind, 1), first) end
  if n == 2 then return string.format('%s %d and %d', name(kind, 2), first, first + 1) end
  return string.format('%s %d to %d', name(kind, n), first, first + n - 1)
end

local function resolve(text)
  return (text:gsub('{{(%a+):(%a+)(%d*)}}', function(kind, direction, n)
    if (kind ~= 'tbl' and kind ~= 'fig') or (direction ~= 'next' and direction ~= 'prev' and direction ~= 'back') then
      return nil
    end
    local label = reference(kind, direction, (n == '') and 1 or tonumber(n))
    if label == nil then
      io.stderr:write(string.format('report-xref: no %s to point to for {{%s:%s%s}}\n',
                                    (kind == 'tbl') and 'table' or 'figure', kind, direction, n))
      return nil
    end
    return label
  end))
end

return {
  {
    traverse = 'topdown',
    Table     = function(el) if #el.caption.long > 0 then tables = tables + 1 end end,
    Figure    = function(el) if #el.caption.long > 0 then figures = figures + 1 end end,
    RawBlock  = count_raw,
    RawInline = count_raw,
    Str       = function(el)
      if el.text:find('{{', 1, true) then
        local replaced = resolve(el.text)
        if replaced ~= el.text then return pandoc.Str(replaced) end
      end
    end,
  },
  {
    -- A "next" reference is resolved before the table or figure it points to has been seen, so check afterwards that
    -- the document really has that many.
    Pandoc = function(doc)
      if needed.tbl > tables then
        io.stderr:write(string.format('report-xref: a reference points to Table %d, but the document has only %d\n', needed.tbl, tables))
      end
      if needed.fig > figures then
        io.stderr:write(string.format('report-xref: a reference points to Figure %d, but the document has only %d\n', needed.fig, figures))
      end
    end,
  }
}
