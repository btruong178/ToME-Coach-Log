-- Extract plain values from T-Engine objects without copying internal references.
local read = {}

-- Call an optional engine method with its receiver and any arguments.
-- pcall protects against getter errors; it does not prevent side effects.
function read.call_method(object, method_name, ...)
  if not object or type(object[method_name]) ~= "function" then
    return nil
  end

  local success, value = pcall(object[method_name], object, ...)
  if success then
    return value
  end
  return nil
end

-- Preserve false and zero; unsupported types become nil.
function read.primitive_value(value)
  local value_type = type(value)
  if value_type == "number" or value_type == "boolean" or value_type == "string" then
    return value
  end
  return nil
end

-- Strip T-Engine inline color markup from display text.
function read.plain_text(value)
  if value == nil then
    return nil
  end
  local cleaned_text = tostring(value):gsub("#[^#]+#", "")
  return cleaned_text
end

-- Copy an explicit allowlist of fields, not the entire engine object.
function read.pick_fields(object, field_names)
  local fields = {}
  if object then
    for _, field_name in ipairs(field_names) do
      fields[field_name] = read.primitive_value(object[field_name])
    end
  end
  return fields
end

-- Copy only primitive data and optionally descend into plain tables.
-- Internal fields and engine class objects are excluded from the snapshot.
function read.copy_values(source, remaining_depth)
  local copied_values = {}
  if type(source) ~= "table" then
    return copied_values
  end

  for key, value in pairs(source) do
    local key_type = type(key)
    if (key_type == "string" or key_type == "number") and not tostring(key):match("^__") then
      if read.primitive_value(value) ~= nil then
        copied_values[tostring(key)] = value
      elseif type(value) == "table" and remaining_depth > 0 and not value.__CLASSNAME then
        copied_values[tostring(key)] = read.copy_values(value, remaining_depth - 1)
      end
    end
  end
  return copied_values
end

-- Stable string ordering makes repeated snapshots and tests predictable.
function read.compare_record_ids(first, second)
  return first.id < second.id
end

return read
