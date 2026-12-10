local prompt = clink.promptfilter(50)

function prompt:filter()
    return "\27[90m" .. clink.get_cwd()
        .. "\27[0m\n\27[32m❯\27[0m ", false
end