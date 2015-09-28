#!/bin/bash -ex
# Download & build breakpad on the local machine
# works on Linux, OS X and Windows
# leaves output in /tmp/prebuilts/google-breakpad/$OS-x86

build_and_install()
{
	solution=$1
	project=$2

	$RD/gyp/gyp --no-circular-check $solution.gyp
	for build in Debug Release; do
		devenv $solution.sln /Build $build /Project $project
		find $build -name '*.exe' -exec cp -va -t $INSTALL/$build {} +
		find $build -name '*.lib' -exec cp -va -t $INSTALL/$build {} +
	done
}

PROJ=google-breakpad
VER=282996a9
LSS_VER=92920301
GYP_VER=1f374df9

MSVS=2013

source $(dirname "$0")/build-common.sh build-common.sh

git clone https://chromium.googlesource.com/breakpad/breakpad --no-checkout sources
cd sources
git checkout $VER

cd src/third_party
git clone https://chromium.googlesource.com/linux-syscall-support --no-checkout lss
cd lss
git checkout $LSS_VER

cd $RD
git clone https://chromium.googlesource.com/external/gyp --no-checkout gyp
cd gyp
git checkout $GYP_VER
cd ..

case "$OS" in
	linux)
		mkdir build
		cd build
		../sources/configure --prefix=/
		make -j$CORES
		make install DESTDIR=$INSTALL
        ;;
        darwin)
                cd $RD/sources

                # This is really finicky. If we end up needing to do things like these very often, we should create a source branch and maintain our changes there.
                patch -p1 <<EOP
--- a/src/common/mac/macho_reader.cc
+++ b/src/common/mac/macho_reader.cc
@@ -481,7 +481,7 @@ bool Reader::WalkSegmentSections(const Segment &segment,
       reporter_->SectionsMissing(segment.name);
       return false;
     }
-    if ((section.flags & SECTION_TYPE) == S_ZEROFILL) {
+    if ((section.flags & SECTION_TYPE) == S_ZEROFILL || (section.flags & SECTION_TYPE) == S_THREAD_LOCAL_ZEROFILL) {
       // Zero-fill sections have a size, but no contents.
       section.contents.start = section.contents.end = NULL;
     } else if (segment.contents.start == NULL &&
EOP

                cd src/tools/mac/dump_syms
                xcodebuild -project dump_syms.xcodeproj -configuration Release -target dump_syms -sdk macosx10.9 GCC_VERSION= GCC_TREAT_WARNINGS_AS_ERRORS=no
                mkdir $INSTALL/bin
                cp build/Release/dump_syms $INSTALL/bin

                cd $RD/sources/src/client/mac
                xcodebuild -project Breakpad.xcodeproj -configuration Release -target Breakpad -sdk macosx10.9 GCC_VERSION=
                install_name_tool -id @executable_path/../Breakpad.framework/Resources/breakpadUtilities.dylib build/Release/breakpadUtilities.dylib
                install_name_tool -id @executable_path/../Breakpad.framework/Breakpad build/Release/Breakpad.framework/Breakpad
                install_name_tool -change @executable_path/../Frameworks/Breakpad.framework/Resources/breakpadUtilities.dylib @executable_path/../Breakpad.framework/Resources/breakpadUtilities.dylib build/Release/Breakpad.framework/Breakpad
                cp -r build/Release/Breakpad.framework $INSTALL

		mkdir -p $INSTALL/include/breakpad
		cd $RD/sources/src
                rsync -av --include '*/' --include '*.h' --exclude '*' --prune-empty-dirs . $INSTALL/include/breakpad
	;;
	windows)
		mkdir $INSTALL/Release $INSTALL/Debug

		cd $RD/sources/src/client/windows
		build_and_install breakpad_client exception_handler

		cd $RD/sources/src/tools/windows/dump_syms
		build_and_install dump_syms dump_syms

		mkdir -p $INSTALL/include/breakpad
		cd $RD/sources/src
		find . -name '*.h' -exec cp -va --parents -t $INSTALL/include/breakpad {} +
	;;
esac

commit_and_push
