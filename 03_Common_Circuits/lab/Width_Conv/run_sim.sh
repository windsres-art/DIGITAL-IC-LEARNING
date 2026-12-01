#!/usr/bin/env bash
# 在 WSL（root）里运行：bash run_sim.sh
set -euo pipefail
# 学习版保留直接的整数常量写法；仅略过已审查的扩展/截断提示。
cd "$(dirname "$0")"

source /root/oss-cad-suite/environment

verilator --lint-only -Wall -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC width_up.v
verilator --lint-only -Wall -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC width_down.v
verilator --lint-only -Wall -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -GIN_W=24 -GOUT_W=32 width_gearbox.v
verilator --lint-only -Wall -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -GIN_W=32 -GOUT_W=24 width_gearbox.v

echo "===== tb_width_conv ====="
# 环回实验中间的缓冲复用第 13 节的 skid_buffer
iverilog -g2012 -o width_conv_sim width_up.v width_down.v width_gearbox.v \
    ../Pipeline_Skid/skid_buffer.v tb_width_conv.v
vvp -n width_conv_sim
echo "波形: width_conv.vcd"

# 满 FIFO 和拼接槽之间的反压；也覆盖非 2 的幂的比例。
fifo_sim=$(mktemp)
trap 'rm -f "$fifo_sim"' EXIT
for ratio in 1 2 3; do
    iverilog -g2012 -s tb_width_up_fifo -Ptb_width_up_fifo.RATIO="$ratio" \
        -o "$fifo_sim" width_up.v ../FIFO/fifo_sync.v width_up_fifo.v tb_width_up_fifo.v
    vvp -n "$fifo_sim"
done
