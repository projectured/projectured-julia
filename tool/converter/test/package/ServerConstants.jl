# The constants of the packages whose value the program computes at its start, because a value of them can change. The rules files in this folder include it.

"""
The constants of the packages of a server, which has the package `HTTP` among them. `make_package_constants` finds them. The five lists of regular expressions are no
equal value for it, because the load gives each thread a place there. The replacement of `access_threaded` gives the one thread of Giulia its place at the first use.
`second` is the second Julia of the rules, which runs the loops of all packages.
"""
function list_server_constants(packages::Vector{Module}, second)
    HTTP = only(package for package in packages if nameof(package) === :HTTP)
    filled = [ConverterModule.make_start_constant(HTTP.Parsers, name)
        for name in (:request_line_regex, :status_line_regex, :header_field_regex, :obs_fold_header_field_regex, :empty_header_field_regex)]
    return reduce(vcat, [make_package_constants(package; fixed_types = Type[VersionNumber], known = filled, second) for package in packages]; init = filled)
end
