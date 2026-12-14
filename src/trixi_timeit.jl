# The value of `timeit_debug_enabled()` is a compile-time constant read from the
# preference "debug_timings", so that disabled timings are optimized away in
# precompiled code. `disable_debug_timings()` and `enable_debug_timings()` override
# it at runtime by redefining `timeit_debug_enabled()`.
const DEBUG_TIMINGS_DEFAULT = @load_preference("debug_timings", true)
DEBUG_TIMINGS_DEFAULT isa Bool ||
    error("The TrixiBase.jl preference \"debug_timings\" must be `true` or `false`, " *
          "but it is $(repr(DEBUG_TIMINGS_DEFAULT)). " *
          "Use `TrixiBase.set_debug_timings_preference!` to set it.")

"""
    timeit_debug_enabled()

Return `true` if [`@trixi_timeit`](@ref) timings are enabled and `false` otherwise.
The default is set by the preference controlled with
[`TrixiBase.set_debug_timings_preference!`](@ref) and can be changed in a running
session with [`disable_debug_timings`](@ref) and [`enable_debug_timings`](@ref).
"""
timeit_debug_enabled() = DEBUG_TIMINGS_DEFAULT

"""
    disable_debug_timings()

Disable all [`@trixi_timeit`](@ref) timings.
The timings should be optimized away, allowing for truly zero-overhead.
Enable timings again with [`enable_debug_timings`](@ref).

This function redefines [`timeit_debug_enabled`](@ref), which invalidates all
compiled code using [`@trixi_timeit`](@ref). The new definition only applies to
code called after control returns to the top level, i.e., calling this function
inside a function does not disable the timings in the remainder of that function.
To disable timings by default without these drawbacks, use
[`TrixiBase.set_debug_timings_preference!`](@ref).

See also [`enable_debug_timings`](@ref), [`@trixi_timeit`](@ref).
"""
disable_debug_timings() = TimerOutputs.disable_debug_timings(@__MODULE__)

"""
    enable_debug_timings()

Enable all [`@trixi_timeit`](@ref) timings.
By default, timings are enabled unless disabled via
[`TrixiBase.set_debug_timings_preference!`](@ref).

The same caveats as for [`disable_debug_timings`](@ref) apply.

See also [`disable_debug_timings`](@ref), [`@trixi_timeit`](@ref).
"""
enable_debug_timings() = TimerOutputs.enable_debug_timings(@__MODULE__)

"""
    TrixiBase.set_debug_timings_preference!(toggle::Bool; force = true)

Set whether [`@trixi_timeit`](@ref) timings are enabled by default.

This sets the preference "debug_timings" to `toggle`. Timings are enabled
by default if the preference is not set.
This affects all packages using [`@trixi_timeit`](@ref), e.g., Trixi.jl.
The preference is stored in the `LocalPreferences.toml` file of the active project.
Restart Julia for the change to take effect; packages depending on TrixiBase.jl
are then precompiled again.

Disabling timings by default is useful for production runs, in particular on GPUs,
where accurate timings require additional synchronization.
In contrast to [`disable_debug_timings`](@ref), this does not invalidate compiled
code. Timings can still be enabled in a running session with
[`enable_debug_timings`](@ref).

If the preference is already set, `force = false` throws an error instead of
overwriting it.
"""
function set_debug_timings_preference!(toggle::Bool; force = true)
    set_preferences!(@__MODULE__, "debug_timings" => toggle; force)
    @info "Please restart Julia and reload TrixiBase.jl for the `debug_timings` change to take effect"
    return nothing
end

# Store main timer for global timing of functions.
# Always call timer() to hide implementation details.
const main_timer = TimerOutput()

"""
    timer()

Main timer for global timing, e.g., to be used with [`@trixi_timeit`](@ref).
"""
timer() = main_timer

"""
    @trixi_timeit timer() "some label" expression

Basically the same as a special case of `@timeit_debug` from
[TimerOutputs.jl](https://github.com/KristofferC/TimerOutputs.jl),
but without `try ... finally ... end` block. Thus, it's not exception-safe,
but it also avoids some related performance problems. Since we do not use
exception handling in Trixi.jl, that's not really an issue.

All `@trixi_timeit` timings can be disabled by default with
[`TrixiBase.set_debug_timings_preference!`](@ref) or in a running session with
[`disable_debug_timings`](@ref).
The timings should then be optimized away, allowing for truly zero-overhead.

See also [`disable_debug_timings`](@ref), [`enable_debug_timings`](@ref).
"""
macro trixi_timeit(timer_output, label, expr)
    timeit_block = quote
        if timeit_debug_enabled()
            local state = $(timeit_begin)($(esc(timer_output)), $(esc(label)))
        end
        local val = $(esc(expr))
        if timeit_debug_enabled()
            $(timeit_end)($(esc(timer_output)), $(esc(label)), state)
        end
        val
    end
end

# The state that `timeit_begin` gives to `timeit_end`. In the primal code, the compiler
# removes the allocation, since `timeit_begin` and `timeit_end` are inlined.
mutable struct TimeitState{G, B, T}
    enabled::Bool
    accumulated_data::TimerOutputs.Section
    gc0::G
    b0::B
    t0::T
    # Only for automatic differentiation. Enzyme.jl gives a shadow only to a type that can
    # hold differentiable data. This field makes Enzyme.jl duplicate the state, and the
    # reverse pass uses the shadow for the state of the reverse section.
    # See the `TrixiBaseEnzymeCoreExt` extension.
    shadow_marker::Float64
end

# The two halves of `@trixi_timeit`. They are separate functions so that automatic
# differentiation tools can attach rules to them, e.g., to time the reverse pass of
# Enzyme.jl (see the `TrixiBaseEnzymeCoreExt` extension).
"""
    TrixiBase.timeit_begin(to::TimerOutput, label)

Open the section `label` of the timer `to` and return the state that
[`TrixiBase.timeit_end`](@ref) needs to close it. Used by [`@trixi_timeit`](@ref).
"""
@inline function timeit_begin(to, label)
    enabled = to.enabled
    if enabled
        accumulated_data = TimerOutputs.push!(to, label)
    else
        # dummy to avoid issues with JET.jl complaining about potentially undefined variables
        accumulated_data = TimerOutputs.Section("")
    end
    gc0 = TimerOutputs.gc_time()
    b0 = TimerOutputs.gc_bytes()
    t0 = TimerOutputs.time_ns()
    return TimeitState(enabled, accumulated_data, gc0, b0, t0, 0.0)
end

"""
    TrixiBase.timeit_end(to::TimerOutput, label, state)

Close the section `label` of the timer `to` opened by [`TrixiBase.timeit_begin`](@ref),
which returned `state`. Used by [`@trixi_timeit`](@ref).
"""
@inline function timeit_end(to, label, state)
    (; enabled, accumulated_data, gc0, b0, t0) = state
    if enabled
        TimerOutputs.do_accumulate!(accumulated_data, t0, b0, gc0)
        TimerOutputs.pop!(to)
    end
    return nothing
end
