# The ottd-p9 toolchain as an image, as emscripten/emsdk is one: clang 17,
# the llvm-cbe fork, goken9cc, plan9port, libc++ as IR for amd64, 386
# and arm, the libraries' sources and the base sets, all at ../pins.  The
# checkout is /ottd-p9, its work/ prefilled; OpenTTD itself is fetched
# at run time (bin/setupottd.sh), or mounted.
#
#	docker build -f image/Dockerfile --target toolchain -t ottd-p9 .
#	docker build -f image/Dockerfile --target vm --build-arg sys=9front -t ottd-p9:9front .
#
# Target vm adds QEMU, p9vm and a system's root (sys: 9front or
# 9legacy), taken from p9vm's published image, and the instance
# bin/setupvm.sh makes; run it with --device /dev/kvm.  A named volume
# on /ottd-p9/work starts as the image's work/ and keeps builds
# between runs (doc/image.md).
ARG sys=9front
FROM ubuntu:24.04 AS toolchain
ENV DEBIAN_FRONTEND=noninteractive PLAN9=/plan9 nine=/9front p9vm=/p9vm
# the setup scripts call sudo apt-get, as on a workstation
RUN apt-get update -qq && \
	apt-get install -y -qq --no-install-recommends sudo ca-certificates git curl
WORKDIR /ottd-p9
# the setup layers, slowest-changing first: each needs only pins and
# its script
COPY pins ./
COPY bin/defs.sh bin/ottddefs.sh bin/setup.sh bin/
# llvm-cbe: only the binary is kept
RUN bin/setup.sh && \
	cd work/llvm-cbe/build/tools/llvm-cbe && \
	mv llvm-cbe /tmp/ && \
	cd /ottd-p9 && \
	rm -rf work/llvm-cbe/* work/llvm-cbe/.git && \
	mkdir -p work/llvm-cbe/build/tools/llvm-cbe && \
	mv /tmp/llvm-cbe work/llvm-cbe/build/tools/llvm-cbe/
COPY bin/setupgoken.sh bin/
RUN bin/setupgoken.sh && rm -rf work/goken9cc/.git
COPY bin/setupp9p.sh bin/
RUN bin/setupp9p.sh && rm -rf /plan9/.git
# the libraries and base sets; OpenTTD's clone and src-ref are made
# again by setupottd.sh at run time, for the tag asked for
COPY bin/setupottd.sh bin/
RUN bin/setupottd.sh && \
	rm -rf work/openttd work/src-ref work/*.zip work/opengfx work/opensfx work/openmsx
COPY . ./
# libc++ as IR, for each architecture
RUN sysroot/libcxx.sh && arch=386 sysroot/libcxx.sh && arch=arm sysroot/libcxx.sh && \
	rm -rf /var/lib/apt/lists/*
LABEL org.opencontainers.image.source=https://github.com/yrk-lab/ottd-p9

# a system's root, from p9vm's image of it
FROM ghcr.io/yrk-lab/p9vm:${sys} AS root

FROM toolchain AS vm
ARG sys
RUN apt-get update -qq && \
	apt-get install -y -qq --no-install-recommends \
		qemu-system-x86 make socat bc netcat-openbsd rsync && \
	rm -rf /var/lib/apt/lists/*
RUN . ./pins && \
	git init -q /p9vm && \
	git -C /p9vm fetch -q --depth 1 "$p9vmgit" "$p9vmrev" && \
	git -C /p9vm -c advice.detachedHead=false checkout -q FETCH_HEAD && \
	rm -rf /p9vm/.git
# the root on /9, linked where the scripts look for it: 9front's
# where setup9front.sh puts it ($nine/root), 9legacy's in work/9legacy
COPY --from=root /9 /9
RUN case $sys in \
	9front) mkdir -p /9front && ln -s /9 /9front/root ;; \
	9legacy) mkdir -p work/9legacy && ln -s /9 work/9legacy/root ;; \
	*) exit 1 ;; \
	esac && \
	bin/setupvm.sh $sys
