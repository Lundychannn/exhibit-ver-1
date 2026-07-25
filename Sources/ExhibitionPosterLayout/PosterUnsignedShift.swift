import Foundation

/// Swift's built-in shift is already logical for UInt64. This explicit operator keeps
/// every hash bit extraction unsigned and makes accidental signed shifts grep-visible.
infix operator >>>: BitwiseShiftPrecedence

@inline(__always)
func >>> (lhs: UInt64, rhs: Int) -> UInt64 {
    precondition((0..<64).contains(rhs))
    var divisor: UInt64 = 1
    for _ in 0..<rhs {
        divisor *= 2
    }
    return lhs / divisor
}
