hl.workspace_rule({ workspace = "1", default = true })

for i = 2, 10 do
    hl.workspace_rule({ workspace = tostring(i) })
end
