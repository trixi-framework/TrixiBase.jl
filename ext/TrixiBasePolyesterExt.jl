# Package extension for adding the Polyester.jl threading backend to TrixiBase.jl.
module TrixiBasePolyesterExt

using Polyester: Polyester
using TrixiBase: TrixiBase, PolyesterBackend

# Use `Polyester.@batch`.
@inline function TrixiBase.parallel_foreach(f::F, iterator, ::PolyesterBackend) where {F}
    Polyester.@batch for i in iterator
        @inline f(i)
    end
end

end # module TrixiBasePolyesterExt
