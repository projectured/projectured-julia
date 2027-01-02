# The store of a task. In Julia, `task_local_storage(:user, name)` keeps a value until the end of the task. Giulia has no such store. A scoped value takes its
# place: it has a dictionary together with the task that it belongs to, because a task gets the scoped values of the task that starts it, and in Julia it
# begins with an empty store.
#
# A scoped value lasts only as long as the call that sets it, and the store of Julia until the end of the task. So the rules of the program name the functions around the uses of the store, such as the loop
# of a server. Such a function makes a store when its task has none:
#
#     function run_loop(server)                 function run_loop(server)
#         task_local_storage(:user, "ann")          return with_task_store(() -> begin
#         answer(server)                                set_task_value!(:user, "ann")
#     end                                               return answer(server)
#                                                   end)
#                                               end
#
# A use of the store outside of each such function stops the run with an error that names `task_store_functions`.

"Whether the rules name the method of `definition` as one with a store for its task."
function has_task_store(names::ProgramNames, definition::Definition)
    isempty(names.rules.task_store_functions) && return false
    called = get_signature_call(definition.form.args[1]).args[1]
    name = get_head(called) === :. && called.args[2] isa QuoteNode ? called.args[2].value : called isa GlobalRef ? called.name : called
    return (definition.owner, name) in names.rules.task_store_functions
end

"The form of a method with the call that makes a store for the task, when the rules ask for it."
function open_task_store(names::ProgramNames, definition::Definition, form)
    has_task_store(names, definition) || return form
    return Expr(form.head, form.args[1], Expr(:block, Expr(:return, Expr(:support, "with_task_store", Expr(:->, Expr(:tuple), form.args[2])))))
end

"The text of a call of `task_local_storage` with these arguments, or `nothing` for a form that Giulia does not have."
function write_task_store!(c::Conversion, arguments)
    isempty(c.names.rules.task_store_functions) && return nothing
    any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments) && return nothing
    isempty(arguments) && return write_value!(c, Expr(:support, "get_task_store"))
    length(arguments) == 1 && return write_value!(c, Expr(:ref, Expr(:support, "get_task_store"), arguments[1]))
    return length(arguments) == 2 ? write_value!(c, Expr(:support, "set_task_value!", arguments...)) : nothing
end
