# A macro that makes methods. Its methods have the lines of this file, also when a loop of another file calls it.

"Give each function of the list `names` a method for a value of the type `type`, which asks the field `field` of the value."
macro ask_field(type, field, names)
    return Expr(:block, (:($(esc(name))(value::$(esc(type))) = $(esc(name))(value.$field)) for name in names.args)...)
end
