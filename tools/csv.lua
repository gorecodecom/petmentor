-- Minimal RFC 4180 CSV reader shared by the converters: quoted fields may contain commas, line breaks and doubled
-- quotes. Runs on stock Lua 5.1 - 5.5, never inside the game.
local M = {}

function M.readAll(path)
  local f = assert(io.open(path, "rb"))
  local text = f:read("*a")
  f:close()
  return text
end

-- Calls onRow(fields) for every record, including the header.
function M.parse(text, onRow)
  local pos, len = 1, #text
  local row, field = {}, nil
  while pos <= len do
    local c = text:sub(pos, pos)
    if c == '"' then
      local parts = {}
      pos = pos + 1
      while true do
        local close = text:find('"', pos, true)
        if not close then
          parts[#parts + 1] = text:sub(pos)
          pos = len + 1
          break
        end
        parts[#parts + 1] = text:sub(pos, close - 1)
        if text:sub(close + 1, close + 1) == '"' then
          parts[#parts + 1] = '"'
          pos = close + 2
        else
          pos = close + 1
          break
        end
      end
      field = table.concat(parts)
    elseif c == "," then
      row[#row + 1] = field or ""
      field = nil
      pos = pos + 1
    elseif c == "\n" or c == "\r" then
      row[#row + 1] = field or ""
      field = nil
      onRow(row)
      row = {}
      if c == "\r" and text:sub(pos + 1, pos + 1) == "\n" then pos = pos + 1 end
      pos = pos + 1
    else
      local stop = text:find('[,\r\n]', pos) or (len + 1)
      field = text:sub(pos, stop - 1)
      pos = stop
    end
  end
  if field ~= nil or #row > 0 then
    row[#row + 1] = field or ""
    onRow(row)
  end
end

-- Calls onRecord(record) with a table keyed by header names.
function M.eachRecord(path, onRecord)
  local header
  M.parse(M.readAll(path), function(row)
    if not header then
      header = {}
      for i, name in ipairs(row) do header[i] = name end
      return
    end
    if #row < 2 then return end
    local record = {}
    for i, name in ipairs(header) do record[name] = row[i] end
    onRecord(record)
  end)
end

return M
