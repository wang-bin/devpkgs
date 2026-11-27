THIS_DIR="$(cd "$(dirname ${BASH_SOURCE[0]})";pwd -P)"
SRC_DIR="$THIS_DIR/../../src/x265/source"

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

OPTS="-GNinja  -DENABLE_PIC=1 -DCMAKE_OSX_DEPLOYMENT_TARGET=10.9 -DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_OSX_ARCHITECTURES=x86_64 -DCMAKE_INSTALL_PREFIX=install"
mkdir -p mac_{arm,x}64/{8,10,12}
cd mac_x64/10
cmake -DENABLE_HDR10_PLUS=1 -DHIGH_BIT_DEPTH=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 -DENABLE_CLI=0 $OPTS "$SRC_DIR"
time ninja install
cd ../12
cmake -DHIGH_BIT_DEPTH=1 -DMAIN12=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 -DENABLE_CLI=0 $OPTS "$SRC_DIR"
time ninja install
cd ../8
ln -sf ../10/libx265.a libx265_main10.a
ln -sf ../12/libx265.a libx265_main12.a
cmake -DEXTRA_LIB="libx265_main12.a;libx265_main10.a"  -DEXTRA_LINK_FLAGS=-L. -DLINKED_10BIT=1 -DLINKED_12BIT=1 -DENABLE_CLI=1 $OPTS "$SRC_DIR"
time ninja install

ln -sf libx265.a libx265_main.a
pwd
ls -l lib*.a
#merge
make_mri >libx265.mri
llvm-ar -M <libx265.mri


cd ../..


OPTS="-DENABLE_PIC=1 -GNinja -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 -DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_INSTALL_PREFIX=install"
cd mac_arm64/10
cmake -DENABLE_HDR10_PLUS=1 -DHIGH_BIT_DEPTH=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 -DENABLE_CLI=0 $OPTS "$SRC_DIR"
time ninja install
cd ../12
cmake -DHIGH_BIT_DEPTH=1 -DMAIN12=1 -DEXPORT_C_API=0 -DENABLE_SHARED=0 -DENABLE_CLI=0 $OPTS "$SRC_DIR"
time ninja install
cd ../8
ln -sf ../10/libx265.a libx265_main10.a
ln -sf ../12/libx265.a libx265_main12.a
cmake -DEXTRA_LIB="libx265_main12.a;libx265_main10.a"  -DEXTRA_LINK_FLAGS=-L. -DLINKED_10BIT=1 -DLINKED_12BIT=1  -DENABLE_CLI=0 $OPTS "$SRC_DIR"
time ninja install

ln -sf libx265.a libx265_main.a

make_mri >libx265.mri
llvm-ar -M <libx265.mri

cd ../..
lipo -create mac_{arm,x}64/8/install/lib/libx265.a -o libx265.a
lipo -create mac_{arm,x}64/8/install/lib/libx265.dylib -o libx265.dylib
#cd mac_arm64/8
#cmake -GNinja -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0 -DCMAKE_BUILD_TYPE=MinSizeRel -DCMAKE_OSX_ARCHITECTURES=arm64 -DCMAKE_INSTALL_PREFIX=install ../../source
#time ninja install
