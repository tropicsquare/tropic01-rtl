
CFLAGS = \
	--binary \
	--timing \
	--top tassic_tb_top \
	-Mdir build \
	-CFLAGS -fcoroutines \
	--trace-fst \
	--trace-params \
	--trace-structs \
	--timescale-override 1fs/1fs \
	--pins-inout-enables \
 	-Wno-fatal \
	-Wno-WIDTHEXPAND \
	-Wno-WIDTHTRUNC \
	-Wno-WIDTHCONCAT \
	-Wno-ASCRANGE

CXX = /usr/bin/clang++

DEFINES = \
	-DSYNTHESIS \
	-DTS_MBIST \
	-DTS_G_LOCK_KEY_DEFINE=0 \
	-DTS_GIT_HASH_CELL_INPUT=90f5faa5 \
	-DD_SPECT_CONST_ROM_CODE_PATH="\"hex/boot_v2.0.1_chsum.hex32_ecc\"" \


INCLUDES = \
	-Irtl/ot_prim_includes \
	-Irtl/ibex_includes \
	-Irtl/ibex_core_rtl \
	-Irtl/mbist_rtl

RTL_FILES = `cat rtl/rtl_file_list`
TB_FILES = tb/tassic_tb_pkg.sv tb/tassic_tb_top.sv

TEST_NAME = basic_test

clean:
	rm -rf build

build: rtl
	mkdir -p build
	verilator -j `nproc` ${CFLAGS} ${DEFINES} ${INCLUDES} ${RTL_FILES} ${TB_FILES} -GG_TEST_NAME="\"${TEST_NAME}\""

test: build
	./build/Vtassic_tb_top
