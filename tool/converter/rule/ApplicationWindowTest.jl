"The tests of the program of the application window that start no window. The script `application-window-tests.jl` tests the window."
module ApplicationWindowTest

using Test
using ..ProgramOptions: check_program_options, describe_wrong_option
using ..TomlTexts

"A TOML text with each form that a file of settings can have."
const TOML_TEXT = "# a comment\ntitle = \"one \\\"two\\\" \\u00e9\"\nsize = 1.25\ncount = -1_000\nis_on = true\nlimit = +inf\npadding = [2, 2.5, \"a\", [1, 2]]\nplain = 'C:\\\\'\nlines = \"\"\"\na\nb \\\n   c\"\"\"\n\n[ColorTheme.light]\ntext = \"#rrggbb\"\npoint = { x = 1, y = -2 }\n\n[ColorTheme.light.accent]\nhue = \"blue\"\nstep = 3\n\n[\"a b\"]\n\n[[item]]\nname = \"first\"\n[[item]]\nname = \"second\"\n[item.inner]\nvalue = 1e3\n"

function test_toml_texts()
    table = parse_toml_text(TOML_TEXT)
    text = format_toml_text(table)
    @test length(text) == 391
    @test format_toml_text(parse_toml_text(text)) == text
    @test table["size"] == 1.25 && table["count"] == -1000 && table["lines"] == "a\nb c" && table["plain"] == "C:\\\\"
end

"The reader names the line of each fault."
function test_toml_faults()
    count = 0
    for text in ("a", "a = ", "a = 1 b = 2", "a = \"x", "a = 1979-05-27", "a = 0x1F", "[a", "[a]\n[a]", "a = 1\na = 2", "a = [1, 2", "a = 1\n[a]", "= 1", "a = \"\\q\"", "a = {b = 1")
        try
            parse_toml_text(text)
        catch exception
            startswith(sprint(showerror, exception), "the TOML text has a fault in line ") && (count += 1)
        end
    end
    @test count == 14
end

"The program takes the options that it can serve, and names each other one."
function test_program_options()
    for option in ("--assistant=acp", "--assistant=none", "--agent-command=/opt/agent --log", "--strict-fault-policy", "--root=/tmp")
        @test describe_wrong_option(option, true) === nothing
    end
    @test describe_wrong_option("--root=/tmp", false) == "unknown option \"--root=/tmp\""
    @test describe_wrong_option("--mcp=9876", true) == "this program does not have the option --mcp yet"
    @test describe_wrong_option("--assistant=ollama", true) == "--assistant is acp or none in this program, not \"ollama\""
    @test describe_wrong_option("--agent-command", true) == "unknown option \"--agent-command\""
    @test describe_wrong_option("-x", true) == "unknown option \"-x\""
    @test check_program_options(["--assistant=acp", "a.json"], "program", "usage\n") === nothing
end

end # module
