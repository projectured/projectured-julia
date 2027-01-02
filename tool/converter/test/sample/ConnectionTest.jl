"The tests of the small program with connections."
module ConnectionTest

using Test
using Sockets
using ..ConnectionProgram

test_connections() = @testset "a server and its client" begin
    listener = ConnectionProgram.open_listener()
    @test isopen(listener) && listener.name == "127.0.0.1"
    answers, other = ConnectionProgram.ask_lines(listener, ["one", "two words", ""])
    @test answers == ["ONE", "TWO WORDS", ""] && string(other) == "127.0.0.1"
    close(listener)
    @test !isopen(listener)
end

test_many_clients() = @testset "a limit for the clients of a server" begin
    listener = ConnectionProgram.open_listener()
    answers, most = ConnectionProgram.ask_many(listener, ["one", "two", "three", "four"], 2)
    @test answers == ["ONE", "TWO", "THREE", "FOUR"] && most in 1:2
    close(listener)
    @test_throws ArgumentError Base.Semaphore(0)
    @test_throws ErrorException Base.release(Base.Semaphore(1))
end

test_waiting_bytes() = @testset "the bytes that wait in a stream" begin
    @test ConnectionProgram.count_waiting("abc", "de") == (5, 4) && ConnectionProgram.count_waiting("a", "") == (1, 0)
end

test_addresses() = @testset "addresses" begin
    @test string(ConnectionProgram.make_address("10.0.0.7", 80).host) == "10.0.0.7" && ConnectionProgram.make_address(IPv4(10, 0, 0, 7), 80).port == 80
    @test string(ConnectionProgram.make_address("::1", 8080).host) == "::1"
    @test ConnectionProgram.is_this_computer("127.0.0.1") && !ConnectionProgram.is_this_computer("10.0.0.7")
    @test ConnectionProgram.is_this_computer_v6("::1") && !ConnectionProgram.is_this_computer_v6("::2")
    @test_throws ArgumentError ConnectionProgram.make_address("no address", 80)
end

end
