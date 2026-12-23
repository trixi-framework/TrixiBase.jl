# This backend always fails, which allows to test that the backend is actually used.
struct FailingTestBackend end

function TrixiBase.parallel_foreach(f, iterator, ::FailingTestBackend)
    error("failing backend")
end

@testset verbose=true "ThreadedBroadcastArray" begin
    @testset verbose=true "$(nameof(typeof(backend)))" for backend in [
        TrixiBase.SerialBackend(),
        TrixiBase.PolyesterBackend(),
        TrixiBase.ThreadsDynamicBackend(),
        TrixiBase.ThreadsStaticBackend(),
        KernelAbstractions.CPU()
    ]
        A = ThreadedBroadcastArray(ones(3, 3), parallelization_backend = backend)
        B = ones(3, 3)

        # The backend must be specified explicitly.
        @test_throws UndefKeywordError ThreadedBroadcastArray(B)

        # Test that all of these operations work.
        @trixi_test_nowarn A .* 2
        @trixi_test_nowarn A .+ B
        @trixi_test_nowarn B .+ A
        @trixi_test_nowarn A .= 0
        @trixi_test_nowarn A .+= 0
        @trixi_test_nowarn A .= B
        @trixi_test_nowarn A .= A .+ B
        @trixi_test_nowarn A .= B .+ A
        @trixi_test_nowarn A .= A .* 2
        @trixi_test_nowarn A .= B .* 2
        @trixi_test_nowarn copyto!(A, B)
        @trixi_test_nowarn copyto!(A,
                                   ThreadedBroadcastArray(B,
                                                          parallelization_backend = backend))

        # Test the results of these operations.
        C = reshape(collect(1.0:9.0), 3, 3)
        copyto!(A, ThreadedBroadcastArray(C, parallelization_backend = backend))
        @test parent(A) == C
        @test parent(A .+ B) == C .+ 1
        @test parent(B .+ A) == C .+ 1
        A .= 2 .* A .+ B
        @test parent(A) == 2 .* C .+ 1
        A .= 3
        @test parent(A) == fill(3.0, 3, 3)
        @test fill!(A, 4) === A
        @test parent(A) == fill(4.0, 3, 3)

        # Dimensions must match.
        @test_throws DimensionMismatch A .= ones(2, 2) .+ 1

        # Test the array interface.
        A[2, 3] = 5
        @test A[2, 3] == parent(A)[2, 3] == 5
        @test size(A) == (3, 3)
        @test pointer(A) == pointer(parent(A))

        # Test that the resulting type of broadcasting is correct.
        @test typeof(A .* 2) == typeof(A)
        @test typeof(A .+ B) == typeof(A)
        @test typeof(B .+ A) == typeof(A)

        # Test that the resulting type of `similar` is correct.
        C = similar(A, Float64, (2, 2))
        @test typeof(C) == typeof(A)
        @test size(C) == (2, 2)
        @test typeof(similar(A, Float64)) == typeof(A)
        C = similar(A, (2, 2))
        @test typeof(C) == typeof(A)
        @test size(C) == (2, 2)
        @test typeof(similar(A)) == typeof(A)

        # Test `convert`.
        @test convert(typeof(A), A) === A
        C = convert(typeof(A), B)
        @test typeof(C) == typeof(A)
        @test parent(C) == B

        # Test sources with a different index style than the wrapped array.
        C = reshape(collect(1.0:9.0), 3, 3)
        copyto!(A, transpose(C))
        @test parent(A) == transpose(C)

        # As for regular arrays, the source can be shorter, but not longer.
        A .= 0
        copyto!(A, transpose(C[1:2, 1:2]))
        @test vec(parent(A)) == [1, 4, 2, 5, 0, 0, 0, 0, 0]
        @test_throws BoundsError copyto!(A, transpose(ones(4, 4)))
    end

    # Test that these operations all use the correct backend.
    B = ones(3, 3)
    A = ThreadedBroadcastArray(ones(3, 3),
                               parallelization_backend = TrixiBase.SerialBackend())
    A2 = ThreadedBroadcastArray(ones(3, 3), parallelization_backend = FailingTestBackend())

    # Test that all of these operations fail (which means they are using the backend).
    @test_throws "failing backend" A2 .* 2
    @test_throws "failing backend" A2 .+ B
    @test_throws "failing backend" B .+ A2
    @test_throws "failing backend" A2 .= 0
    @test_throws "failing backend" A2 .+= 0
    @test_throws "failing backend" A2 .= B
    @test_throws "failing backend" A2 .= A2 .+ B
    @test_throws "failing backend" A2 .= B .+ A2
    @test_throws "failing backend" A2 .= A2 .* 2
    @test_throws "failing backend" A2 .= B .* 2
    @test_throws "failing backend" copyto!(A2, B)
    @test_throws "failing backend" copyto!(A2, A)
end
