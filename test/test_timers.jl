@testset verbose=true "Timers" begin
    @testset verbose=true "`timer()`" begin
        @test (@inferred timer()) isa TrixiBase.TimerOutput

        # Test empty timer output
        TrixiBase.TimerOutputs.reset_timer!(timer())

        timer_output = """
        ────────────────────────────────────────────────────────────
                                  Time              Allocations
                            ─────────────────    ──────────────────
         Tot / % measured:    4.36ms / 0.0%        185KiB / 0.0%
         ─────────────────  ─────────────────    ──────────────────
         Section    ncalls  time  %tot  avg      alloc  %tot  avg
        ────────────────────────────────────────────────────────────

        """
        # Remove "Tot / % measured" line and trailing white spaces
        expected = replace(timer_output, r"Tot / % measured: .*" => "",
                           r"\s+\n" => "\n")
        actual = replace(repr(timer()) * "\n", r"Tot / % measured: .*" => "",
                         r"\s+\n" => "\n")

        # Compare against empty timer output
        @test actual == expected
    end

    @testset verbose=true "`@trixi_timeit`" begin
        # Start with empty timer output
        TrixiBase.TimerOutputs.reset_timer!(timer())

        # Add timer entry with 2 calls
        @trixi_timeit timer() "test timer" sin(0.0)
        @trixi_timeit timer() "test timer" sin(0.0)

        timer_output = """
        ────────────────────────────────────────────────────────────────────────────────────────────
                                           Time                             Allocations
                             ────────────────────────────────    ──────────────────────────────────
         Tot / % measured:            23.7ms / 0.1%                        55.6KiB / 1.3%
         ──────────────────  ────────────────────────────────    ──────────────────────────────────
         Section     ncalls    time    %tot     avg                alloc    %tot      avg
        ────────────────────────────────────────────────────────────────────────────────────────────
         test timer       2  19.8μs  100.0%  9.89μs  ████████       752B  100.0%     376B  ████████
        ────────────────────────────────────────────────────────────────────────────────────────────

        """
        # Remove "Tot / % measured" line and trailing white spaces and replace
        # the "test timer" line (but don't remove it, we want to check that it's there).
        expected = replace(timer_output, r"Tot / % measured: .*" => "",
                           r"test timer\s+2\s.*" => "test timer 2",
                           r"\s+\n" => "\n")
        actual = replace(repr(timer()) * "\n", r"Tot / % measured: .*" => "",
                         r"test timer\s+2\s.*" => "test timer 2",
                         r"\s+\n" => "\n")

        # Compare against expected timer output
        @test actual == expected
    end

    @testset verbose=true "disable and enable timings using disable_debug_timings and enable_debug_timings" begin
        # Start with empty timer output
        TrixiBase.TimerOutputs.reset_timer!(timer())

        # Disable timings
        disable_debug_timings()

        # These two timings should be disabled
        @trixi_timeit timer() "test timer" sin(0.0)
        @trixi_timeit timer() "test timer" sin(0.0)

        # Enable timings
        enable_debug_timings()

        # This timing should be counted
        @trixi_timeit timer() "test timer 2" sin(0.0)

        timer_output = """
        ──────────────────────────────────────────────────────────────────────────────────────────────
                                             Time                             Allocations
                               ────────────────────────────────    ──────────────────────────────────
          Tot / % measured:             56.7ms / 0.0%                        3.20MiB / 0.0%
         ────────────────────  ────────────────────────────────    ──────────────────────────────────
         Section       ncalls    time    %tot     avg                alloc    %tot      avg
        ──────────────────────────────────────────────────────────────────────────────────────────────
         test timer 2       1  22.5μs  100.0%  22.5μs  ████████       704B  100.0%     704B  ████████
        ──────────────────────────────────────────────────────────────────────────────────────────────

        """
        # Remove "Tot / % measured" line and trailing white spaces and replace
        # the "test timer 2" line (but don't remove it, we want to check that it's there).
        expected = replace(timer_output, r"Tot / % measured: .*" => "",
                           r"test timer 2\s+1\s.*" => "test timer 2",
                           r"\s+\n" => "\n")
        actual = replace(repr(timer()) * "\n", r"Tot / % measured: .*" => "",
                         r"test timer 2\s+1\s.*" => "test timer 2",
                         r"\s+\n" => "\n")

        # Compare against expected timer output
        @test actual == expected
    end

    @testset verbose=true "disable and enable timings using disable_timer! and enable_timer!" begin
        # Start with empty timer output
        TrixiBase.TimerOutputs.reset_timer!(timer())

        # Disable timer
        TrixiBase.TimerOutputs.disable_timer!(timer())

        # These two timings should be disabled
        @trixi_timeit timer() "test timer" sin(0.0)
        @trixi_timeit timer() "test timer" sin(0.0)

        # Enable timer
        TrixiBase.TimerOutputs.enable_timer!(timer())

        # This timing should be counted
        @trixi_timeit timer() "test timer 2" sin(0.0)

        timer_output = """
        ──────────────────────────────────────────────────────────────────────────────────────────────
                                             Time                             Allocations
                               ────────────────────────────────    ──────────────────────────────────
          Tot / % measured:             56.7ms / 0.0%                        3.20MiB / 0.0%
         ────────────────────  ────────────────────────────────    ──────────────────────────────────
         Section       ncalls    time    %tot     avg                alloc    %tot      avg
        ──────────────────────────────────────────────────────────────────────────────────────────────
         test timer 2       1  22.5μs  100.0%  22.5μs  ████████       704B  100.0%     704B  ████████
        ──────────────────────────────────────────────────────────────────────────────────────────────

        """
        # Remove "Tot / % measured" line and trailing white spaces and replace
        # the "test timer 2" line (but don't remove it, we want to check that it's there).
        expected = replace(timer_output, r"Tot / % measured: .*" => "",
                           r"test timer 2\s+1\s.*" => "test timer 2",
                           r"\s+\n" => "\n")
        actual = replace(repr(timer()) * "\n", r"Tot / % measured: .*" => "",
                         r"test timer 2\s+1\s.*" => "test timer 2",
                         r"\s+\n" => "\n")

        # Compare against expected timer output
        @test actual == expected
    end

    @testset verbose=true "preference `debug_timings`" begin
        # Run `code` in a new Julia process with the active project `project_dir`.
        # TrixiBase.jl is loaded from the active project of this process.
        function run_julia(code, project_dir)
            load_path = join(["@", Base.active_project(), "@stdlib"],
                             Sys.iswindows() ? ";" : ":")
            cmd = `$(Base.julia_cmd()) --startup-file=no --project=$project_dir -e $code`
            cmd = addenv(cmd, "JULIA_LOAD_PATH" => load_path)
            out = IOBuffer()
            err = IOBuffer()
            succeeded = success(pipeline(cmd; stdout = out, stderr = err))
            return succeeded, String(take!(out)), String(take!(err))
        end

        # Print whether timings are enabled and the number of recorded timings
        code_timings = """
        using TrixiBase
        f() = @trixi_timeit timer() "test timer" sin(0.0)
        f()
        print(timeit_debug_enabled(), " ", length(timer().inner_timers))
        enable_debug_timings()
        f()
        print(" ", timeit_debug_enabled(), " ", length(timer().inner_timers))
        """

        mktempdir() do project_dir
            touch(joinpath(project_dir, "Project.toml"))

            # Default without preference
            succeeded, out, err = run_julia(code_timings, project_dir)
            @test succeeded
            @test out == "true 1 true 1"

            # Disable timings by default
            code_set = "using TrixiBase; TrixiBase.set_debug_timings_preference!(false)"
            succeeded, out, err = run_julia(code_set, project_dir)
            @test succeeded
            @test occursin("Please restart Julia", err)
            preferences = read(joinpath(project_dir, "LocalPreferences.toml"), String)
            @test occursin("debug_timings = false", preferences)

            # Timings are disabled by default, but can be enabled at runtime
            succeeded, out, err = run_julia(code_timings, project_dir)
            @test succeeded
            @test out == "false 0 true 1"

            # Invalid value of the preference
            write(joinpath(project_dir, "LocalPreferences.toml"),
                  "[TrixiBase]\ndebug_timings = \"no\"\n")
            succeeded, out, err = run_julia("using TrixiBase", project_dir)
            @test !succeeded
            @test occursin("The TrixiBase.jl preference \"debug_timings\" must be " *
                           "`true` or `false`, but it is \"no\".", err)
        end
    end
end;
