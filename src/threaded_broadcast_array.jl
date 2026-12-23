"""
    ThreadedBroadcastArray(array; parallelization_backend)

Wrap `array` and redefine broadcasting and common operations like `fill!` and `copyto!`
to be executed with [`TrixiBase.parallel_foreach`](@ref) and the `parallelization_backend`.

When this type is used for the initial condition of an `ODEProblem`, the broadcasts
in the time integration are multithreaded, independent of the time integration method.
The original array can be obtained with `parent`.

See [`TrixiBase.parallel_foreach`](@ref) for the available backends.
When a custom backend type is used, it must have a constructor without arguments.

See [TrixiParticles.jl#722](https://github.com/trixi-framework/TrixiParticles.jl/pull/722)
for more details and benchmarks.
"""
struct ThreadedBroadcastArray{T, N, A <: AbstractArray{T, N}, P} <: AbstractArray{T, N}
    array::A
    parallelization_backend::P

    function ThreadedBroadcastArray(array::AbstractArray{T, N};
                                    parallelization_backend) where {T, N}
        new{T, N, typeof(array), typeof(parallelization_backend)}(array,
                                                                  parallelization_backend)
    end
end

Base.parent(A::ThreadedBroadcastArray) = A.array
Base.pointer(A::ThreadedBroadcastArray) = pointer(parent(A))
Base.size(A::ThreadedBroadcastArray) = size(parent(A))
Base.IndexStyle(::Type{<:ThreadedBroadcastArray}) = IndexLinear()

function Base.similar(A::ThreadedBroadcastArray, ::Type{T}, dims::Base.Dims) where {T}
    return ThreadedBroadcastArray(similar(A.array, T, dims);
                                  parallelization_backend = A.parallelization_backend)
end

function Base.convert(::Type{ThreadedBroadcastArray{T, N, A, P}},
                      a::AbstractArray) where {T, N, A, P}
    if a isa ThreadedBroadcastArray{T, N, A, P}
        return a
    end

    # TODO we only have the type `P` here and just assume that we can do `P()`.
    return ThreadedBroadcastArray(convert(A, a), parallelization_backend = P())
end

Base.@propagate_inbounds function Base.getindex(A::ThreadedBroadcastArray, i...)
    return getindex(A.array, i...)
end

Base.@propagate_inbounds function Base.setindex!(A::ThreadedBroadcastArray, x, i...)
    setindex!(A.array, x, i...)
    return A
end

# For things like `A .= 0` where `A` is a `ThreadedBroadcastArray`.
function Base.fill!(A::ThreadedBroadcastArray{T}, x) where {T}
    xT = x isa T ? x : convert(T, x)::T
    parallel_foreach(eachindex(A.array), A.parallelization_backend) do i
        @inbounds A.array[i] = xT
    end

    return A
end

# Based on
# copyto_unaliased!(deststyle::IndexStyle, dest::AbstractArray, srcstyle::IndexStyle, src::AbstractArray)
# defined in base/abstractarray.jl.
function Base.copyto!(dest::ThreadedBroadcastArray, src::AbstractArray)
    if eachindex(dest) == eachindex(src)
        # Shared-iterator implementation.
        parallel_foreach(eachindex(dest), dest.parallelization_backend) do I
            @inbounds dest.array[I] = src[I]
        end
    else
        # Dual-iterator implementation.
        # Threaded loops don't support `zip`, so we loop over the linear index instead.
        length(src) <= length(dest) || throw(BoundsError(dest, length(src)))

        indices_src = eachindex(src)
        parallel_foreach(Base.OneTo(length(src)), dest.parallelization_backend) do i
            I = indices_src[i]
            @inbounds dest.array[i] = src[I]
        end
    end

    return dest
end

# Broadcasting style for `ThreadedBroadcastArray`.
struct ThreadedBroadcastStyle{P} <: Broadcast.AbstractArrayStyle{1} end

function Broadcast.BroadcastStyle(::Type{ThreadedBroadcastArray{T, N, A, P}}) where {T, N,
                                                                                     A, P}
    return ThreadedBroadcastStyle{P}()
end

# The threaded broadcast style wins over any other array style.
# For things like `A .+ B` where `A` is a `ThreadedBroadcastArray` and `B` is a
# `RecursiveArrayTools.ArrayPartition`.
#
# https://docs.julialang.org/en/v1/manual/interfaces/
# "It is worth noting that you do not need to (and should not) define both argument orders
# of this call;
# defining one is sufficient no matter what order the user supplies the arguments in."
function Broadcast.BroadcastStyle(s1::ThreadedBroadcastStyle,
                                  ::Broadcast.AbstractArrayStyle)
    return s1
end

# To avoid ambiguity with the function above.
function Broadcast.BroadcastStyle(s1::ThreadedBroadcastStyle,
                                  ::Broadcast.DefaultArrayStyle)
    return s1
end

# Based on copyto!(dest::AbstractArray, bc::Broadcasted{Nothing})
# defined in base/broadcast.jl.
# For things like `A .= B .+ C` where `A` is a `ThreadedBroadcastArray`.
function Broadcast.copyto!(dest::ThreadedBroadcastArray,
                           bc::Broadcast.Broadcasted{Nothing})
    # Check bounds.
    axes(dest.array) == axes(bc) || Broadcast.throwdm(axes(dest.array), axes(bc))

    bc_ = Base.Broadcast.preprocess(dest.array, bc)

    parallel_foreach(eachindex(bc_), dest.parallelization_backend) do i
        @inbounds dest.array[i] = bc_[i]
    end
    return dest
end

# For things like `C = A .+ B` where `A` or `B` is a `ThreadedBroadcastArray`.
# `C` will be allocated with this function.
function Base.similar(::Broadcast.Broadcasted{ThreadedBroadcastStyle{P}},
                      ::Type{T}, dims) where {T, P}
    # TODO we only have the type `P` here and just assume that we can do `P()`.
    return ThreadedBroadcastArray(similar(Array{T}, dims), parallelization_backend = P())
end
