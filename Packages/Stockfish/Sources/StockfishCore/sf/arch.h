#ifndef CC_ARCH_H
#define CC_ARCH_H
// Chess Coach: pick SIMD from the target arch (plain NEON on arm64, no dotprod, so every iPhone works)
#if defined(__aarch64__) && !defined(USE_NEON)
    #define USE_NEON 8
#endif
#if (defined(__LP64__) || defined(_WIN64)) && !defined(IS_64BIT)
    #define IS_64BIT
#endif
#endif
