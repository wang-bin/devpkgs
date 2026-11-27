cd 8bit
do_cmake "$cmake_params ../source -DENABLE_ASSEMBLY=ON -DEXPORT_C_API:BOOL=ON -DENABLE_CLI:BOOL=ON -DEXTRA_LINK_FLAGS=-L. -DLINKED_10BIT:BOOL=ON -DLINKED_12BIT:BOOL=ON -DEXTRA_LIB=libx265_main10.a;libx265_main12.a"


https://github.com/rdp/ffmpeg-windows-build-helpers/issues/209
https://github.com/videolan/x265/blob/master/build/vc12-x86_64/multilib.bat
