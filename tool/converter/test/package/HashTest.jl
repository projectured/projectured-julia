"The tests of the packages SHA and Base64, with the values of the standards."
module HashTest

using Base64: base64decode, base64encode
using SHA: hmac_sha256, sha1, sha256, sha3_256, sha512
using Test

function test_hashes()
    @test bytes2hex(sha256("abc")) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
    @test bytes2hex(sha256(UInt8[])) == "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
    # A text that fills more than one block, and one whose end needs a block of its own.
    @test bytes2hex(sha256("a"^200)) == "c2a908d98f5df987ade41b5fce213067efbcc21ef2240212a41e54b5e7c28ae5"
    @test bytes2hex(sha256(SubString("xabcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", 2))) == "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"
    @test sha256(IOBuffer("abc")) == sha256("abc")
end

function test_keyed_hashes()
    @test bytes2hex(hmac_sha256(Vector{UInt8}("Jefe"), "what do ya want for nothing?")) == "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    @test bytes2hex(hmac_sha256(fill(0xaa, 131), "Test Using Larger Than Block-Size Key - Hash Key First")) == "60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54"
end

function test_other_hashes()
    @test bytes2hex(sha1("abc")) == "a9993e364706816aba3e25717850c26c9cd0d89d"
    @test bytes2hex(sha512("abc")) == "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f"
    @test bytes2hex(sha3_256("abc")) == "3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532"
end

function test_base64()
    @test [base64encode(text) for text in ("", "f", "fo", "foo", "foob")] == ["", "Zg==", "Zm8=", "Zm9v", "Zm9vYg=="]
    @test [String(base64decode(text)) for text in ("", "Zg==", "Zm8=", "Zm9v", "Zm9vYg==")] == ["", "f", "fo", "foo", "foob"]
    bytes = UInt8[mod(7 * place, 256) for place in 1:2000]
    @test base64decode(base64encode(bytes)) == bytes
    @test_throws ArgumentError base64decode("Zg=")
end

end
