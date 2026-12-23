# All `using` calls are in this file, so that one can run any test file
# after running only this file.
using Test: @test, @test_throws, @testset, @inferred
using TrixiTest: @trixi_test_nowarn, @trixi_testset
using TrixiBase
# Load the package extensions for the threading backends.
using KernelAbstractions: KernelAbstractions
using Polyester: Polyester
