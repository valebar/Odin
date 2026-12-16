package test_internal

import "base:intrinsics"
import "core:c"
import "core:testing"

// Windows arm64 passes the composites of a variadic call as integers in general purpose registers or on the
// stack, never as homogeneous aggregates, and those over 16 bytes by reference.
// See `lbAbiArm64::windows_variadic_composite` and `lb_emit_windows_arm64_va_arg`.

C_Vararg_Hfa   :: struct { a, b: f32 }               // an HFA on other arm64 targets
C_Vararg_Odd   :: struct { a: u8, b: u16, c: u8 }    // 6 bytes
C_Vararg_Wide  :: struct { a: i128 }                 // 16 byte aligned
C_Vararg_Pair  :: struct { a: f64, b: i64 }          // 16 bytes
C_Vararg_Large :: struct { a: [5]i64 }               // over 16 bytes

C_Vararg_Composites :: struct {
	hfa:   C_Vararg_Hfa,
	odd:   C_Vararg_Odd,
	wide:  C_Vararg_Wide,
	pair:  C_Vararg_Pair,
	large: C_Vararg_Large,
	last:  f64,
}

c_vararg_read_composites :: proc "c" (out: ^C_Vararg_Composites, #c_vararg args: ..any) {
	list: c.va_list
	intrinsics.c_va_start(&list, args)
	defer intrinsics.c_va_end(&list)
	out.hfa   = intrinsics.c_va_arg(&list, C_Vararg_Hfa)
	out.odd   = intrinsics.c_va_arg(&list, C_Vararg_Odd)
	out.wide  = intrinsics.c_va_arg(&list, C_Vararg_Wide)
	out.pair  = intrinsics.c_va_arg(&list, C_Vararg_Pair)
	out.large = intrinsics.c_va_arg(&list, C_Vararg_Large)
	out.last  = intrinsics.c_va_arg(&list, f64)
}

// A named HFA of a variadic procedure is passed in general purpose registers too.
c_vararg_named_hfa :: proc "c" (hfa: C_Vararg_Hfa, #c_vararg args: ..any) -> f64 {
	list: c.va_list
	intrinsics.c_va_start(&list, args)
	defer intrinsics.c_va_end(&list)
	return f64(hfa.a) + f64(hfa.b) + intrinsics.c_va_arg(&list, f64)
}

@(test)
c_vararg_windows_arm64_composites :: proc(t: ^testing.T) {
	// `out` is in x0, then: hfa in x1, odd in x2, wide in x4 and x5 (skipping x3 to start in an even register),
	// pair in x6 and x7, and large (by reference) and last on the stack.
	v: C_Vararg_Composites
	large := C_Vararg_Large{{1, 2, 3, 4, 5}}
	c_vararg_read_composites(&v,
		C_Vararg_Hfa{1.5, -2.25},
		C_Vararg_Odd{0xab, 0xcdef, 0x12},
		C_Vararg_Wide{i128(1) << 100 | 7},
		C_Vararg_Pair{0.5, -9},
		large,
		f64(42),
	)
	testing.expect_value(t, v.hfa,   C_Vararg_Hfa{1.5, -2.25})
	testing.expect_value(t, v.odd,   C_Vararg_Odd{0xab, 0xcdef, 0x12})
	testing.expect_value(t, v.wide,  C_Vararg_Wide{i128(1) << 100 | 7})
	testing.expect_value(t, v.pair,  C_Vararg_Pair{0.5, -9})
	testing.expect_value(t, v.large, large)
	testing.expect_value(t, v.last,  f64(42))

	testing.expect_value(t, c_vararg_named_hfa(C_Vararg_Hfa{1, 2}, f64(4)), f64(7))
}

C_Vararg_Split :: struct {
	words:     [6]i64,
	wide_next: bool, // whether `wide` or `pair` follows the words
	pair:      C_Vararg_Pair,
	wide:      C_Vararg_Wide,
	last:      i64,
}

c_vararg_read_split :: proc "c" (out: ^C_Vararg_Split, #c_vararg args: ..any) {
	list: c.va_list
	intrinsics.c_va_start(&list, args)
	defer intrinsics.c_va_end(&list)
	for &word in out.words {
		word = intrinsics.c_va_arg(&list, i64)
	}
	if out.wide_next {
		out.wide = intrinsics.c_va_arg(&list, C_Vararg_Wide)
	} else {
		out.pair = intrinsics.c_va_arg(&list, C_Vararg_Pair)
	}
	out.last = intrinsics.c_va_arg(&list, i64)
}

C_Vararg_Read       :: proc "c" (out: ^C_Vararg_Split, #c_vararg args: ..any)
C_Vararg_Named_Pair :: proc "c" (out: ^C_Vararg_Split, w1, w2, w3, w4, w5, w6: i64, pair: C_Vararg_Pair, #c_vararg args: ..any)

c_vararg_named_pair :: proc "c" (out: ^C_Vararg_Split, w1, w2, w3, w4, w5, w6: i64, pair: C_Vararg_Pair, #c_vararg args: ..any) {
	list: c.va_list
	intrinsics.c_va_start(&list, args)
	defer intrinsics.c_va_end(&list)
	out.words = {w1, w2, w3, w4, w5, w6}
	out.pair  = pair
	out.last  = intrinsics.c_va_arg(&list, i64)
}

@(test)
c_vararg_windows_arm64_split :: proc(t: ^testing.T) {
	words := [6]i64{1, 2, 3, 4, 5, 6}
	want  := C_Vararg_Split{words = words, pair = {0.5, -9}, last = 77}

	// `out` is in x0 and the words in x1 to x6, so only x7 is left: pair is split between x7 and the stack.
	v: C_Vararg_Split
	c_vararg_read_split(&v, i64(1), i64(2), i64(3), i64(4), i64(5), i64(6), C_Vararg_Pair{0.5, -9}, i64(77))
	testing.expect_value(t, v, want)

	// A 16 byte aligned composite is never split: it skips x7 and starts on the stack.
	w := C_Vararg_Split{wide_next = true}
	c_vararg_read_split(&w, i64(1), i64(2), i64(3), i64(4), i64(5), i64(6), C_Vararg_Wide{i128(1) << 100 | 7}, i64(88))
	testing.expect_value(t, w, C_Vararg_Split{words = words, wide_next = true, wide = {i128(1) << 100 | 7}, last = 88})

	// A named pair is split the same way, which a call with all of it variadic shows from either side.
	n: C_Vararg_Split
	(C_Vararg_Named_Pair)(rawptr(c_vararg_read_split))(&n, 1, 2, 3, 4, 5, 6, {0.5, -9}, i64(77))
	testing.expect_value(t, n, want)

	m: C_Vararg_Split
	(C_Vararg_Read)(rawptr(c_vararg_named_pair))(&m, i64(1), i64(2), i64(3), i64(4), i64(5), i64(6), C_Vararg_Pair{0.5, -9}, i64(77))
	testing.expect_value(t, m, want)
}

C_Vararg_V4 :: #simd[4]f32
C_Vararg_V2 :: #simd[2]f32

C_Vararg_Vectors :: struct {
	v2:   C_Vararg_V2,
	v4:   C_Vararg_V4,
	last: i64,
}

c_vararg_read_vectors :: proc "c" (out: ^C_Vararg_Vectors, #c_vararg args: ..any) {
	list: c.va_list
	intrinsics.c_va_start(&list, args)
	defer intrinsics.c_va_end(&list)
	out.v2   = intrinsics.c_va_arg(&list, C_Vararg_V2)
	out.v4   = intrinsics.c_va_arg(&list, C_Vararg_V4)
	out.last = intrinsics.c_va_arg(&list, i64)
}

// A named vector of a variadic procedure is passed in general purpose registers too.
c_vararg_named_vector :: proc "c" (v: C_Vararg_V4, #c_vararg args: ..any) -> i64 {
	list: c.va_list
	intrinsics.c_va_start(&list, args)
	defer intrinsics.c_va_end(&list)
	return i64(intrinsics.simd_reduce_add_ordered(v)) + intrinsics.c_va_arg(&list, i64)
}

@(test)
c_vararg_windows_arm64_vectors :: proc(t: ^testing.T) {
	// No SIMD register is used: `out` is in x0, then v2 in x1, v4 in x2 and x3 (as a 16 byte aligned
	// composite), and last in x4.
	v: C_Vararg_Vectors
	c_vararg_read_vectors(&v, C_Vararg_V2{5, 6}, C_Vararg_V4{1, 2, 3, 4}, i64(77))
	testing.expect_value(t, v.v2,   C_Vararg_V2{5, 6})
	testing.expect_value(t, v.v4,   C_Vararg_V4{1, 2, 3, 4})
	testing.expect_value(t, v.last, i64(77))

	testing.expect_value(t, c_vararg_named_vector(C_Vararg_V4{1, 2, 3, 4}, i64(5)), i64(15))
}
