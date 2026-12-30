local bad = 0
for _, f in ipairs(arg) do
    local ok, err = loadfile(f)
    if not ok then bad = bad + 1; print("SYNTAX ERROR", err) end
end
print((#arg - bad) .. "/" .. #arg .. " files parse")
