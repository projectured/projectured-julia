"A small program that writes a file while it loads, so it has no second run."
module LoadWriteProgram

write("/dev/null", "a text")

for name in (:get_first, :get_second)
    @eval $name() = $(string(name))
end

end
