#!/bin/bash
# 复现 Intel icpx 2026.0 full-LTO 调试信息 fragment 崩溃
#   LLVM ERROR: Broken module found ...
#   "fragment is larger than or outside of variable" / "fragment covers entire variable"
#
# 自包含：gusdf.cpp / pcm.cpp 是两个真实 PhysX 源文件的预处理产物，
#         已把绝对路径替换为 <physx>，不依赖任何外部头文件或源码树，
#         只需要 icpx 2026.0 即可复现。
#
# 已验证的三条根因条件：
#   1) 必须【跨 TU full-LTO 合并】—— 单独链接 gusdf.cpp 不崩。
#   2) 最小触发集就是这两个 TU：GuSDF + GuPCMContactSphereMesh，
#      两者共享同一套 PhysX 调试类型图，合并后 SROA 生成越界 fragment。
#   3) 【链接顺序敏感】—— gusdf 必须在前：
#         gusdf.o pcm.o  -> 崩溃
#         pcm.o gusdf.o  -> 通过
#      （LTO 按链接顺序合并，先合并模块的调试类型成为规范类型。）
#
# 规避：把 GuSDF 单独降到 -g1 即可，其余文件保留 -g3 + full-LTO。
set -uo pipefail
cd "$(dirname "$0")"

CXX=/opt/intel/oneapi/compiler/2026.0/bin/icpx
FLAGS="-g3 -O2 -flto=auto -O3 -DNDEBUG -std=c++14 -fPIC -Wno-unused-command-line-argument"

echo "=== 编译两个 TU 为 LTO bitcode ==="
$CXX $FLAGS -c gusdf.cpp -o gusdf.o
$CXX $FLAGS -c pcm.cpp   -o pcm.o

echo "=== full-LTO 链接（崩溃点，注意 gusdf.o 在前）==="
$CXX $FLAGS -fuse-ld=lld -shared gusdf.o pcm.o -o repro.so
echo "EXIT: $?"
