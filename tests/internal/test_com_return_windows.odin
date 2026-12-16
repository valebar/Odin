package test_internal

import "core:testing"

// On Windows a "com" method returns a struct through a hidden pointer after `this`, and returns that pointer as well,
// which an MSVC caller may read the result through. Every way an Odin procedure returns has to return it.
// See `lb_com_method_return`.

Com_Ret_S8     :: struct { a, b: i32 }
Com_Ret_Pair   :: struct { s: Com_Ret_S8, n: i32 } // (Com_Ret_S8, i32)
Com_Ret_Object :: struct { calls: i32 }

com_ret_get :: proc "com" (this: ^Com_Ret_Object, x: i32) -> Com_Ret_S8 {
	return {x, x*2}
}

// `return call()` passes the hidden pointer on to the callee
com_ret_forward :: proc "com" (this: ^Com_Ret_Object, x: i32) -> Com_Ret_S8 {
	return com_ret_get(this, x+1)
}

// `r := call(); return r` has the callee write straight through the hidden pointer
com_ret_local :: proc "com" (this: ^Com_Ret_Object, x: i32) -> Com_Ret_S8 {
	r := com_ret_get(this, x+2)
	return r
}

com_ret_deferred :: proc "com" (this: ^Com_Ret_Object, x: i32) -> Com_Ret_S8 {
	defer this.calls += 1
	return {x+3, 0}
}

com_ret_pair :: proc "com" (this: ^Com_Ret_Object, x: i32) -> (Com_Ret_S8, i32) {
	return {x, x}, x+4
}

@(test)
com_return_pointer :: proc(t: ^testing.T) {
	// Calls `method` as the C function it is. "system" is its convention, which LLVM keeps apart from "c" on x86.
	check :: proc(t: ^testing.T, method: rawptr, obj: ^Com_Ret_Object, want: $T, loc := #caller_location) {
		Raw :: proc "system" (this: ^Com_Ret_Object, result: ^T, x: i32) -> ^T
		result: T
		returned := (Raw)(method)(obj, &result, 1)
		testing.expect_value(t, returned, &result, loc)
		testing.expect_value(t, result, want, loc)
	}

	obj: Com_Ret_Object
	check(t, rawptr(com_ret_get),      &obj, Com_Ret_S8{1, 2})
	check(t, rawptr(com_ret_forward),  &obj, Com_Ret_S8{2, 4})
	check(t, rawptr(com_ret_local),    &obj, Com_Ret_S8{3, 6})
	check(t, rawptr(com_ret_deferred), &obj, Com_Ret_S8{4, 0})
	testing.expect_value(t, obj.calls, 1)
	check(t, rawptr(com_ret_pair),     &obj, Com_Ret_Pair{{1, 1}, 5})
}
