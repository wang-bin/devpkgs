THIS_DIR="$(cd "$(dirname ${BASH_SOURCE[0]})";pwd -P)"
SRC_DIR="$THIS_DIR/../../src/x265/source"

ARCH=$1
: ${ARCH:=x86_64}
merge() {
    llvm-ar -M <<EOF
CREATE install/lib/libx265.a
ADDLIB libx265_main.a
ADDLIB libx265_main10.a
ADDLIB libx265_main12.a
END
EOF
}

make_mri() {
   echo create install/lib/libx265.a
   for a in libx265_main libx265_main10 libx265_main12; do
     test -f ${a}.a && echo "addlib ${a}.a"
   done
   echo save
   echo end
}

OPTS="-GNinja -DCMAKE_TOOLCHAIN_FILE=$THIS_DIR/../../cmake/tools/linux.clang.cmake -DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_SYSTEM_PROCESSOR=$ARCH -DCMAKE_INSTALL_PREFIX=install -DUSE_LIBCXX=1 -DLINUX_SYSROOT=$LINUX_SYSROOT -DENABLE_PIC=1"
OPTS+=" -DENABLE_CLI=0 -DENABLE_ASSEMBLY=1"
mkdir -p linux-$ARCH/{8,10,12}
cd linux-$ARCH/10
cmake -DHIGH_BIT_DEPTH=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 $OPTS "$SRC_DIR"
time ninja install
cd ../12
cmake -DHIGH_BIT_DEPTH=1 -DMAIN12=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 $OPTS "$SRC_DIR"
time ninja install
cd ../8
ln -sf ../10/libx265.a libx265_main10.a
ln -sf ../12/libx265.a libx265_main12.a
cmake -DEXTRA_LIB="libx265_main12.a;libx265_main10.a"  -DEXTRA_LINK_FLAGS=-L. -DLINKED_10BIT=1 -DLINKED_12BIT=1 $OPTS "$SRC_DIR"
time ninja install

ln -sf libx265.a libx265_main.a

make_mri >libx265.mri
llvm-ar -M <libx265.mri
#cd linux_$ARCH
#cmake -DCROSS_COMPILE_ARM=1 -GNinja -DCMAKE_TOOLCHAIN_FILE=../cmake-tools/linux.clang.cmake -DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_SYSTEM_PROCESSOR=$ARCH -DCMAKE_INSTALL_PREFIX=install -DUSE_LIBCXX=1 -DLINUX_SYSROOT=$LINUX_SYSROOT -DENABLE_PIC=1 -DHIGH_BIT_DEPTH=0 ../source
#time ninja install
#cd -
