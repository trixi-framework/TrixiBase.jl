abstract type AbstractThreadingBackend end

"""
    TrixiBase.SerialBackend()

Pass as last argument to [`TrixiBase.parallel_foreach`](@ref) to run the loop serially.
"""
struct SerialBackend <: AbstractThreadingBackend end

"""
    TrixiBase.PolyesterBackend()

Pass as last argument to [`TrixiBase.parallel_foreach`](@ref) to make the loop multithreaded
with `Polyester.@batch`.

!!! note
    This requires Polyester.jl to be loaded.
"""
struct PolyesterBackend <: AbstractThreadingBackend end

"""
    TrixiBase.ThreadsDynamicBackend()

Pass as last argument to [`TrixiBase.parallel_foreach`](@ref) to make the loop multithreaded
with `Threads.@threads :dynamic`.
"""
struct ThreadsDynamicBackend <: AbstractThreadingBackend end

"""
    TrixiBase.ThreadsStaticBackend()

Pass as last argument to [`TrixiBase.parallel_foreach`](@ref) to make the loop multithreaded
with `Threads.@threads :static`.
"""
struct ThreadsStaticBackend <: AbstractThreadingBackend end

"""
    TrixiBase.parallel_foreach(f, iterator, parallelization_backend)

Call `f(i)` for each `i` in `iterator`, using the threading implementation selected by
`parallelization_backend`.

Possible parallelization backends are:
- [`TrixiBase.SerialBackend`](@ref) to disable multithreading
- [`TrixiBase.PolyesterBackend`](@ref) to use `Polyester.@batch` (requires Polyester.jl
  to be loaded)
- [`TrixiBase.ThreadsDynamicBackend`](@ref) to use `Threads.@threads :dynamic`
- [`TrixiBase.ThreadsStaticBackend`](@ref) to use `Threads.@threads :static`
- Any `KernelAbstractions.Backend` to execute the loop as a GPU kernel

Other packages can add methods for their own backend types.

!!! warning "Warning"
    This function does not necessarily work for general iterators. For example,
    it does not necessarily support general iterables such as `eachline(filename)`.
"""
function parallel_foreach end

# Serial loop.
@inline function parallel_foreach(f::F, iterator, ::SerialBackend) where {F}
    for i in iterator
        @inline f(i)
    end
end

# Use `Threads.@threads :dynamic`.
@inline function parallel_foreach(f::F, iterator, ::ThreadsDynamicBackend) where {F}
    Threads.@threads :dynamic for i in iterator
        @inline f(i)
    end
end

# Use `Threads.@threads :static`.
@inline function parallel_foreach(f::F, iterator, ::ThreadsStaticBackend) where {F}
    Threads.@threads :static for i in iterator
        @inline f(i)
    end
end

# The method for `PolyesterBackend` is defined in the TrixiBasePolyesterExt extension.
# This less specific method is only called when the extension is not loaded.
function parallel_foreach(f, iterator, backend::AbstractThreadingBackend)
    message = "`parallel_foreach` is not implemented for `$(nameof(typeof(backend)))`."
    if backend isa PolyesterBackend
        message *= " Polyester.jl must be loaded to use this backend."
    end
    error(message)
end
