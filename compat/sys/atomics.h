#pragma once

static inline int __atomic_inc(volatile int* value) { return __sync_fetch_and_add(value, 1); }
static inline int __atomic_dec(volatile int* value) { return __sync_fetch_and_sub(value, 1); }
static inline int __atomic_swap(int next, volatile int* value) { return __sync_lock_test_and_set(value, next); }
static inline int __atomic_cmpxchg(int expected, int next, volatile int* value) { return !__sync_bool_compare_and_swap(value, expected, next); }
