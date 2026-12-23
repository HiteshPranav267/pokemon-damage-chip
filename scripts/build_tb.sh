# Shared by the other scripts.  build_tb <rtl folder> <small|fast> <output folder> [extra option]
build_tb() {
  local define=""
  if [ "$2" = fast ]; then define="+define+FAST"; fi
  mkdir -p "$3"
  # UNUSEDSIGNAL is off because dropping low bits is how this design divides.
  verilator --binary --timing --assert -Wall -Wno-UNUSEDSIGNAL -Wno-fatal -j 1 \
    --top-module tb_damage $define ${4:-} --Mdir "$3" -o tb "$1"/*.sv tb/tb_damage.sv \
    > "$3.build.log" 2>&1 || { cat "$3.build.log"; return 1; }
}
