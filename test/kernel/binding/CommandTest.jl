# Commands: a table declares the command of its kind of part once, a key starts it
# at the selection, a route carries it to its part with the rest of the route as
# the place, a shared command has one method for each kind of part, and a listing
# tells each command apart by its identity.

using ProjecturedKernel.IntentModule
using ProjecturedKernel.IoMapModule
import ProjecturedKernel.ProjectionModule
import ProjecturedKernel.ProjectionModule: Projection, PrinterContext, read_routed_child

# What a command of the probes did, and where.
struct ShelfProbeOperation <: Operation
    action::Symbol
    place::Any
end

# Two answers are the same when they did the same at the same place: a path is a
# value, which `is_reference_equal` compares.
Base.:(==)(a::ShelfProbeOperation, b::ShelfProbeOperation) =
    a.action === b.action &&
    (a.place === nothing || b.place === nothing ? a.place === b.place :
                                                   is_reference_equal(a.place, b.place))

@command RefillShelfJarCommand "Refill the jar"

@document struct ShelfProbeJar
    label::String = ""
end

@document struct ShelfProbe
    left::ShelfProbeJar = ShelfProbeJar()
    right::ShelfProbeJar = ShelfProbeJar()
    locked::Bool = false
end

@gestures ShelfProbe begin
    when(!doc.locked)
    KeyDown(:w; ctrl) => ClearShelfSlotCommand => "Clear the slot" =>
        ShelfProbeOperation(:clear, place)
    (KeyDown(:y; ctrl), KeyDown(:z; ctrl, shift)) => RestoreShelfSlotCommand => "Restore the slot" =>
        ShelfProbeOperation(:restore, place)
    nothing => LabelShelfCommand => "Label the shelf" => ShelfProbeOperation(:label, place)
    when(KeyDown(k; ctrl, alt), k in (:left, :right)) =>
        TurnShelfCommand(direction::Symbol = k) => "Turn the shelf" =>
        ShelfProbeOperation(command.direction, place)
    KeyDown(:r; ctrl) => RefillShelfJarCommand => ShelfProbeOperation(:refill_shelf, place)
    KeyDown(:f5;) => RefillShelfJarCommand
    KeyPress('q') => "Mark the shelf" => ShelfProbeOperation(:gesture, nothing)
end

@gestures ShelfProbeJar begin
    KeyDown(:r; ctrl) => RefillShelfJarCommand => ShelfProbeOperation(:refill_jar, place)
end

# A container of the shelf and its two jars, with no reader of its own: the default
# reader walks a route into the child that it names.
struct ShelfProbeProjection <: Projection end
struct ShelfProbeJarProjection <: Projection end
ProjectionModule.print_document(p::ShelfProbeJarProjection, recursion, input, context) =
    SimpleIoMap(p, input, input)
function ProjectionModule.print_document(p::ShelfProbeProjection, recursion, input, context)
    jar = ShelfProbeJarProjection()
    ChildrenIoMap(p, input, input,
                  Any[(0, 0, print_document(jar, jar, input.left, context)),
                      (0, 10, print_document(jar, jar, input.right, context))])
end

_shelf_probe_key(key; modifiers...) = KeyDown(key, ModifierKeys(; modifiers...); time = 0.0)
_shelf_probe_path(names...) = extend_reference(EmptyReference(), FieldReferenceStep.(names)...)

function test_command()
@testset "Command" begin

    @testset "a table declares its commands: the type, the text, the method" begin
        @test ClearShelfSlotCommand <: Command
        @test describe_command(ClearShelfSlotCommand()) == "Clear the slot"
        @test describe_command(TurnShelfCommand) == "Turn the shelf"
        @test TurnShelfCommand(:left).direction === :left
        @test describe_command(RefillShelfJarCommand()) == "Refill the jar"
        shelf = ShelfProbe()
        @test make_command_operation(LabelShelfCommand(), shelf, _shelf_probe_path("left")) ==
              ShelfProbeOperation(:label, _shelf_probe_path("left"))
        # A kind of part with no method declines.
        @test make_command_operation(LabelShelfCommand(), ShelfProbeJar(), EmptyReference()) === nothing
    end

    @testset "a key starts the command at the selection" begin
        shelf = ShelfProbe()
        shelf.selection = _shelf_probe_path("right")
        @test read_gesture(shelf, _shelf_probe_key(:w; ctrl = true)) ==
              ShelfProbeOperation(:clear, _shelf_probe_path("right"))
        # Two keys start one command.
        @test read_gesture(shelf, _shelf_probe_key(:y; ctrl = true)) ==
              ShelfProbeOperation(:restore, _shelf_probe_path("right"))
        @test read_gesture(shelf, _shelf_probe_key(:z; ctrl = true, shift = true)) ==
              ShelfProbeOperation(:restore, _shelf_probe_path("right"))
        # A field of the command comes from the variable of the pattern.
        @test read_gesture(shelf, _shelf_probe_key(:left; ctrl = true, alt = true)) ==
              ShelfProbeOperation(:left, _shelf_probe_path("right"))
        # A key with no body names a command whose method is written.
        @test read_gesture(shelf, _shelf_probe_key(:f5)) ==
              ShelfProbeOperation(:refill_shelf, _shelf_probe_path("right"))
        # A gesture binding of the same table stays as it is.
        @test read_gesture(shelf, KeyPress('q'; time = 0.0)) == ShelfProbeOperation(:gesture, nothing)
    end

    @testset "a block `when` is a condition of each command, read with the place" begin
        shelf = ShelfProbe(locked = true)
        shelf.selection = _shelf_probe_path("left")
        @test read_gesture(shelf, _shelf_probe_key(:w; ctrl = true)) === nothing
        @test make_command_operation(ClearShelfSlotCommand(), shelf, EmptyReference()) === nothing
        @test read_gesture(shelf, KeyPress('q'; time = 0.0)) === nothing
    end

    @testset "a command is a payload: the method does it at the place" begin
        shelf = ShelfProbe()
        shelf.selection = _shelf_probe_path("left")
        @test read_gesture(shelf, ClearShelfSlotCommand()) ==
              ShelfProbeOperation(:clear, _shelf_probe_path("left"))
        @test read_gesture(shelf, ClearShelfSlotCommand(); place = _shelf_probe_path("right")) ==
              ShelfProbeOperation(:clear, _shelf_probe_path("right"))
        # A command with a field that a menu names.
        @test read_gesture(shelf, TurnShelfCommand(:right); place = EmptyReference()) ==
              ShelfProbeOperation(:right, EmptyReference())
        # A part nearer the place answered, so no part further out takes it.
        @test read_gesture(shelf, ClearShelfSlotCommand();
                           answer = ShelfProbeOperation(:nearer, nothing)) === nothing
    end

    @testset "a listing tells each command apart by its identity" begin
        shelf = ShelfProbe()
        shelf.selection = _shelf_probe_path("left")
        listed = read_gesture(shelf, CollectIntents()).intents
        commands = [intent.command for intent in listed]
        @test count(==(RestoreShelfSlotCommand()), commands) == 2
        @test LabelShelfCommand() in commands
        # A command whose field comes from the gesture can not be made with no gesture.
        turn = only(intent for intent in listed if intent.description == "Turn the shelf")
        @test turn.command === nothing && turn.operation === nothing
        label = only(intent for intent in listed if intent.command == LabelShelfCommand())
        @test label.gesture === nothing
        @test label.operation == ShelfProbeOperation(:label, _shelf_probe_path("left"))
        mark = only(intent for intent in listed if intent.description == "Mark the shelf")
        @test mark.command === nothing
        # The keys of a command in a kind of part.
        @test length(collect_command_keys(ShelfProbe, RestoreShelfSlotCommand())) == 2
        @test length(collect_command_keys(ShelfProbe, RefillShelfJarCommand())) == 2
        @test length(collect_command_keys(ShelfProbeJar, RefillShelfJarCommand())) == 1
        @test isempty(collect_command_keys(ShelfProbe, LabelShelfCommand()))
    end

    @testset "a route carries a command to its part, with the rest of the route as the place" begin
        shelf = ShelfProbe()
        shelf.selection = _shelf_probe_path("left")
        projection = ShelfProbeProjection()
        iomap = print_document(projection, projection, shelf, PrinterContext())
        # The jar has a method of the shared command, so the nearest part answers.
        to_right = Intent(RefillShelfJarCommand(), nothing, "", "", _shelf_probe_path("right"))
        @test read_intent(projection, projection, to_right, iomap).operation ==
              ShelfProbeOperation(:refill_jar, EmptyReference())
        # The jar has no method of this command: the shelf does it at the right
        # jar, not at the selection, which is the left one.
        clear = Intent(ClearShelfSlotCommand(), nothing, "", "", _shelf_probe_path("right"))
        @test read_intent(projection, projection, clear, iomap).operation ==
              ShelfProbeOperation(:clear, _shelf_probe_path("right"))
        # An empty route: the part reads the command at itself.
        at_shelf = Intent(ClearShelfSlotCommand(), nothing, "", "", EmptyReference())
        @test read_intent(projection, projection, at_shelf, iomap).operation ==
              ShelfProbeOperation(:clear, EmptyReference())
        # A listing with a route lists each command at the rest of the route.
        listing = Intent(CollectIntents(), nothing, "", "", _shelf_probe_path("right"))
        intents = read_intent(projection, projection, listing, iomap).operation.intents
        clear_row = only(intent for intent in intents if intent.command == ClearShelfSlotCommand())
        @test clear_row.operation == ShelfProbeOperation(:clear, _shelf_probe_path("right"))
    end

    @testset "a command binding is data apart from the method of its command" begin
        binding = GestureBinding(KeyDownPattern(:k; modifiers = [:ctrl]), ClearShelfSlotCommand();
                                 domain = "settings")
        @test is_command_binding(binding)
        @test get_binding_command(binding) == ClearShelfSlotCommand()
        @test binding.description == "Clear the slot"
        shelf = ShelfProbe()
        shelf.selection = _shelf_probe_path("left")
        @test fire_gesture_bindings([binding], shelf, _shelf_probe_key(:k; ctrl = true);
                                    selection = shelf.selection) ==
              ShelfProbeOperation(:clear, _shelf_probe_path("left"))
        @test !is_command_binding(only(b for b in collect_document_gesture_bindings(ShelfProbe)
                                       if b.description == "Mark the shelf"))
    end
end
end
