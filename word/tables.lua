-- Word build: fit tables to the page width, set them in a smaller font,
-- and set table notes in a smaller font. Used by Dofiles\23_latex.do.
local function wrap(blocks, style)
  return { pandoc.Div(blocks, pandoc.Attr("", {}, { ["custom-style"] = style })) }
end

local function style_rows(rows)
  for _, row in ipairs(rows) do
    for _, cell in ipairs(row.cells) do
      local blocks = {}
      for _, b in ipairs(cell.contents) do
        if b.t == "Plain" then b = pandoc.Para(b.content) end
        table.insert(blocks, b)
      end
      if #blocks == 0 then blocks = { pandoc.Para({ pandoc.Str("\u{00A0}") }) } end
      cell.contents = wrap(blocks, "Table Text")
    end
  end
end

function Table(tbl)
  local n = #tbl.colspecs
  if n > 1 then
    local first = 0.30
    if n >= 7 then first = 0.20 elseif n >= 5 then first = 0.26 end
    local rest = (1 - first) / (n - 1)
    for i, cs in ipairs(tbl.colspecs) do
      cs[2] = (i == 1) and first or rest
    end
  end
  style_rows(tbl.head.rows)
  for _, body in ipairs(tbl.bodies) do
    style_rows(body.head)
    style_rows(body.body)
  end
  style_rows(tbl.foot.rows)
  return tbl
end

function Para(p)
  local first = p.content[1]
  -- keep each "Table N." title on the same page as its table
  if first and first.t == "Strong" and pandoc.utils.stringify(first):match("^Table") then
    return wrap({ p }, "Table Title")
  end
  if first and first.t == "Str" and first.text == "Notes:" then
    return wrap({ p }, "Table Notes")
  end
end
