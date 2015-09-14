#!/bin/bash -ex
# Download & build breakpad on the local machine
# works on Linux and OS X
# TODO: get it working on Windows
# leaves output in /tmp/prebuilts/google-breakpad/$OS-x86

PROJ=google-breakpad
VER=282996a9
LSS_VER=92920301

source $(dirname "$0")/build-common.sh build-common.sh

git clone https://chromium.googlesource.com/breakpad/breakpad --no-checkout sources
cd sources
git checkout $VER

cd src/third_party
git clone https://chromium.googlesource.com/linux-syscall-support --no-checkout lss
cd lss
git checkout $LSS_VER

mkdir $RD/build
cd $RD/build

../sources/configure --prefix=/
make -j$CORES

make install DESTDIR=$INSTALL

commit_and_push
