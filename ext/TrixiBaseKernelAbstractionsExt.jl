# Package extension for adding KernelAbstractions.jl backends to TrixiBase.jl.
module TrixiBaseKernelAbstractionsExt

using KernelAbstractions: KernelAbstractions, @kernel, @index
using TrixiBase: TrixiBase

# On GPUs, execute `f` inside a GPU kernel with KernelAbstractions.jl.
@inline function TrixiBase.parallel_foreach(f::F, iterator,
                                            backend::KernelAbstractions.Backend) where {F}
    # On the GPU, we can only loop over `1:N`. Therefore, we loop over `1:length(iterator)`
    # and index with `iterator[eachindex(iterator)[i]]`.
    # Note that this only works with vector-like iterators that support arbitrary indexing.
    indices = eachindex(iterator)
    ndrange = length(indices)

    # Skip empty loops.
    ndrange == 0 && return

    # Call the generic kernel that is defined below, which only calls a function with
    # the global GPU index.
    generic_kernel(backend)(ndrange = ndrange) do i
        @inbounds @inline f(iterator[indices[i]])
    end

    KernelAbstractions.synchronize(backend)
end

@kernel function generic_kernel(f)
    i = @index(Global)
    @inline f(i)
end

end # module TrixiBaseKernelAbstractionsExt
