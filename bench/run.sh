#!/bin/sh
set -eu
case_number=${1:-1}
mkdir -p build
iverilog -g2005 -s bench_nor_check -o build/bench-nor bench/bench_nor.v bench/bench_nor_check.v
cd build
case "$case_number" in
    1|2) vvp ./bench-nor "+case=$case_number" ;;
    3) vvp ./bench-nor +case=3 +media=../media/r1-rollover.mem ;;
    4) vvp ./bench-nor +case=4 +media=../media/r1-partial-erase.mem ;;
    *) exit 2 ;;
esac
