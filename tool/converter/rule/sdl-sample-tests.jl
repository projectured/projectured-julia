# Tests the declarations of SDL in the converter, with the small program `SdlSample.jl`.
#
#     julia --startup-file=no --project=environment/all tool/converter/rule/sdl-sample-tests.jl [<giulia>]
#
# Without <giulia>, the tests of the program run in Julia, and the converter writes its text. With it, they also run in Giulia.
# The window has the driver `dummy` and the renderer that draws into memory, so it needs no screen and no graphics card.

ENV["SDL_VIDEODRIVER"] = "dummy"
ENV["SDL_RENDER_DRIVER"] = "software"

using Test
import SimpleDirectMediaLayer
include(joinpath(@__DIR__, "LibraryFolders.jl"))
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: add_support_files!, read_library_files, read_day_record, count_day, is_accepted, SUPPORT_FOLDER

const SDL_RULES = include(joinpath(@__DIR__, "SdlSampleRules.jl"))
const SDL_LIBRARY = isempty(ARGS) ? add_support_files!(read_library_files(joinpath(@__DIR__, "..", "test", "library")), SUPPORT_FOLDER) : read_giulia_library(ARGS[1])
const SDL_PROGRAM = convert_program(SDL_RULES, SDL_LIBRARY)

# Giulia looks for a library in the folders of the system. These are the folders of the files that Julia uses.
const LIBRARY_FOLDERS = find_library_folders(SimpleDirectMediaLayer.LibSDL2.SDL2_ttf_jll.LIBPATH[])

@testset "the declarations of SDL" begin
    @testset "in Julia" begin
        SdlSampleTest.test_sdl_picture()
        SdlSampleTest.test_sdl_window()
        SdlSampleTest.test_sdl_events()
    end

    @testset "the text" begin
        refused = [converted for converted in SDL_PROGRAM.definitions if !is_accepted(converted)]
        isempty(refused) || foreach(converted -> println(converted.thing, " ", keys(converted.reasons)), refused)
        @test isempty(refused) && isempty(SDL_PROGRAM.failures)
        @test count(converted -> endswith(converted.definition.file, "LibSDL2.jl"), SDL_PROGRAM.definitions) < 200
    end

    isempty(ARGS) || @testset "the tests in both languages" begin
        mktempdir() do folder
            faults = withenv(() -> write_day_reports(SDL_RULES, abspath(ARGS[1]), folder), "LD_LIBRARY_PATH" => LIBRARY_FOLDERS)
            @test faults == String[]
            record = open(read_day_record, joinpath(folder, "day-record.tsv"))
            counts = count_day(record, "window")
            # A check that fails in both languages gives the same outcome too, so each test must pass.
            @test all(test -> test.julia == "passed", record.tests)
            @test counts.tests == counts.same == 3 && counts.checks == counts.same_checks == 5
            counts.tests == counts.same || print(read(joinpath(folder, "day-record.tsv"), String))
        end
    end
end
