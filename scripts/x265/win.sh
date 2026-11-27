THIS_DIR="$(cd "$(dirname ${BASH_SOURCE[0]})";pwd -P)"
SRC_DIR="$THIS_DIR/../../src/x265/source"

ARCH=$1
: ${ARCH:=x64}
merge() {
    llvm-ar -M <<EOF
CREATE install/lib/x265-static.lib
ADDLIB libx265_main.lib
ADDLIB libx265_main10.lib
ADDLIB libx265_main12.lib
END
EOF
}

make_mri() {
   echo create install/lib/x265-static.lib
   for a in libx265_main libx265_main10 libx265_main12; do
     test -f ${a}.lib && echo "addlib ${a}.lib"
   done
   echo save
   echo end
}

OPTS="-GNinja -DCMAKE_TOOLCHAIN_FILE=$THIS_DIR/../../cmake/tools/windows.clang.cmake -DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_SYSTEM_PROCESSOR=$ARCH -DCMAKE_INSTALL_PREFIX=install"
OPTS+=" -DENABLE_CLI=0 -DENABLE_ASSEMBLY=1"
mkdir -p win-$ARCH/{8,10,12}
cd win-$ARCH/10
cmake -DHIGH_BIT_DEPTH=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 $OPTS "$SRC_DIR"
time ninja install -v
cd ../12
cmake -DHIGH_BIT_DEPTH=1 -DMAIN12=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 $OPTS "$SRC_DIR"
time ninja install -v
cd ../8
ln -sf ../10/x265-static.lib libx265_main10.lib
ln -sf ../12/x265-static.lib libx265_main12.lib
cmake -DEXTRA_LIB="libx265_main12.lib;libx265_main10.lib"  -DEXTRA_LINK_FLAGS=-L. -DLINKED_10BIT=1 -DLINKED_12BIT=1 $OPTS "$SRC_DIR"
time ninja install -v

ln -sf x265-static.lib libx265_main.lib

make_mri >libx265.mri
llvm-ar -M <libx265.mri
