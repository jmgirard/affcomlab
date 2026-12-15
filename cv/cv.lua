-- Builds the CV body from cv/cv.yml (read as pandoc metadata) and publications.bib.
-- Every entry becomes a call to a function in cv/style.typ; see scripts/build_cv.sh.

local stringify = pandoc.utils.stringify
local SELF = 'Girard, J. M.'

-- Markdown inlines -> Typst markup inside a content block
local function typst(x)
  if x == nil then return 'none' end
  local inl = pandoc.utils.type(x) == 'Inlines' and x or pandoc.Inlines(x)
  local doc = pandoc.Pandoc({ pandoc.Plain(inl) })
  local out = pandoc.write(doc, 'typst', { wrap_text = 'wrap-none' })
  return '[' .. out:gsub('%s+$', '') .. ']'
end

local function dates(item)
  if not item.start then return nil end
  local s, e = stringify(item.start), item['end'] and stringify(item['end'])
  if not e or e == s then return pandoc.Inlines(s) end
  if e:lower() == 'present' then e = 'Present' end
  return pandoc.Inlines(s .. ' – ' .. e)
end

local function entry(item)
  local what = item.what
  if item.url then what = { pandoc.Link(what, stringify(item.url)) } end
  local function list(xs)
    if pandoc.utils.type(xs) == 'Inlines' then xs = { xs } end
    local out = {}
    for _, x in ipairs(xs) do table.insert(out, typst(x) .. ',') end
    return '(' .. table.concat(out) .. ')'
  end
  return string.format('#entry(%s, when: %s, where: %s, lines: %s, inline: %s)',
    typst(what), typst(dates(item)), list(item.where or {}), list(item.lines or {}),
    tostring(item.inline == true))
end

-- Publications ---------------------------------------------------------------

local function read(path)
  local f = assert(io.open(path)); local s = f:read('a'); f:close(); return s
end

local bibtext = read('publications.bib')

-- site-only fields that pandoc's bibtex reader drops, e.g. award = {Best Paper Award}
local awards, preprints = {}, {}
for key, body in bibtext:gmatch('@%w+{([^,]+),(.-)\n}') do
  awards[key] = body:match('award = {([^}]*)}')
  preprints[key] = body:match('preprint = {([^}]*)}')
  if preprints[key] then preprints[key] = preprints[key]:gsub('\\_', '_') end
end

-- APA adds a, b to same-author same-year entries; a CV lists them in full, so drop it
local function no_suffix(inl)
  return inl:walk({ Str = function(s)
    s.text = s.text:gsub('^(%(%d%d%d%d)%l(%).*)', '%1%2'):gsub('^press%l(%).*)', 'press%1')
    return s
  end })
end

-- Format every entry with apa.csl, the title linked to its DOI, URL, or preprint; in press first
local function references()
  local refs = pandoc.read(bibtext, 'bibtex').meta.references
  for _, r in ipairs(refs) do
    local url = r.doi and ('https://doi.org/' .. stringify(r.doi)) or (r.url and stringify(r.url)) or preprints[r.id]
    if url then r.title = pandoc.MetaInlines({ pandoc.Link(r.title, url) }) end
    r.doi, r.url = nil, nil
    if stringify(r.issued or '') == 'in press' then r.issued = { literal = 'in press' } end
  end
  local doc = pandoc.utils.citeproc(pandoc.Pandoc({}, {
    references = refs, csl = 'apa.csl',
    nocite = pandoc.MetaInlines({ pandoc.Cite({ pandoc.Str('@*') }, { pandoc.Citation('*', 'NormalCitation') }) }),
  }))
  local meta, out = {}, {}
  for i, r in ipairs(refs) do
    local y = stringify(r.issued or '')
    meta[r.id] = { type = r.type or 'article', year = tonumber(y:match('%d%d%d%d')) or 9999 }
  end
  doc:walk({ Div = function(d)
    local key = d.identifier:match('^ref%-(.+)')
    if not key then return end
    local inl = no_suffix(pandoc.utils.blocks_to_inlines(d.content))
    if awards[key] then inl:insert(pandoc.Str(' [' .. awards[key] .. ']')) end
    local text = typst(inl):gsub(SELF:gsub('%.', '%%.'), '*%0*', 1)
    table.insert(out, { text = text, type = meta[key].type, year = meta[key].year, n = #out })
  end })
  table.sort(out, function(a, b)
    if a.year ~= b.year then return a.year > b.year end
    return a.n < b.n
  end)
  return out
end

local function publications(types, refs)
  local want, items = {}, {}
  for _, t in ipairs(types) do want[stringify(t)] = true end
  for _, r in ipairs(refs) do
    if want[r.type] then table.insert(items, r.text .. ',') end
  end
  return '#pubs((' .. table.concat(items) .. '))'
end

-- Resources page -------------------------------------------------------------

-- Groups from resources.qmd: each `## Heading` named in `titles` becomes a group,
-- each `### [name](url)` card an item, and the card's paragraph its detail line.
local function site_groups(titles)
  local want, groups, group, item = {}, {}, nil, nil
  for _, t in ipairs(titles) do want[stringify(t)] = true end
  pandoc.read(read('resources.qmd'), 'markdown'):walk({
    Header = function(h)
      if h.level == 2 then
        group = want[stringify(h)] and { title = h.content, items = {} } or nil
        if group then table.insert(groups, group) end
      elseif h.level == 3 and group then
        item = { what = h.content, inline = true }
        table.insert(group.items, item)
      end
    end,
    Para = function(p)
      local tag = #p.content == 1 and p.content[1].t == 'Span'
      if group and item and not item.lines and not tag then
        local text = p.content:clone()
        local last = text[#text]
        if last and last.t == 'Str' then last.text = last.text:gsub('%.$', '') end
        item.lines = { text }
      end
    end,
  })
  return groups
end

-- Document --------------------------------------------------------------------

function Pandoc(doc)
  local m, out = doc.meta, {}
  local function add(s) table.insert(out, s) end
  local contact = {}
  for _, c in ipairs(m.contact) do table.insert(contact, '"' .. stringify(c) .. '",') end
  add('#import "style.typ": *')
  add(string.format('#show: cv.with(name: "%s", contact: (%s))', stringify(m.name), table.concat(contact)))
  local refs
  for _, s in ipairs(m.sections) do
    add('#section[' .. stringify(s.title) .. ']')
    if s.note then add('#note' .. typst(s.note)) end
    for _, item in ipairs(s.items or {}) do add(entry(item)) end
    local groups = s.groups or (s.resources and site_groups(s.resources)) or {}
    for _, g in ipairs(groups) do
      add('#group' .. typst(g.title))
      for _, item in ipairs(g.items) do add(entry(item)) end
    end
    if s.publications then
      refs = refs or references()
      add(publications(s.publications, refs))
    end
  end
  return pandoc.Pandoc({ pandoc.RawBlock('typst', table.concat(out, '\n')) })
end
