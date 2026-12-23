@testset verbose=true "parallel_foreach" begin
    # Run in a new process without Polyester.jl to test the error message.
    code = """
    using TrixiBase
    try
        TrixiBase.parallel_foreach(identity, 1:10, TrixiBase.PolyesterBackend())
    catch e
        print(e.msg)
    end
    """
    cmd = `$(Base.julia_cmd()) --project=$(Base.active_project()) -e $code`
    @test occursin("Polyester.jl must be loaded", read(cmd, String))

    @testset verbose=true "$(nameof(typeof(backend)))" for backend in [
        TrixiBase.SerialBackend(),
        TrixiBase.PolyesterBackend(),
        TrixiBase.ThreadsDynamicBackend(),
        TrixiBase.ThreadsStaticBackend(),
        KernelAbstractions.CPU()
    ]
        # Test that each iteration is executed exactly once.
        result = zeros(Int, 100)
        TrixiBase.parallel_foreach(1:100, backend) do i
            result[i] += i
        end
        @test result == 1:100

        # Test empty loops.
        TrixiBase.parallel_foreach(i -> error("not empty"), 1:0, backend)
    end
end
