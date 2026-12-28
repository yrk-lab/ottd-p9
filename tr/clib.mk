# clib.mk: the C libraries translated with the game, zlib and liblzma
# usage: <tr/clib.mk, with ZLIB and XZ where their sources are

# tr/translate.sh reads this too, as shell.  ZL and XZL name the sources
# under $ZLIB and $XZ/src.  zlib's flags are what its configure finds.
ZL=adler32 compress crc32 deflate gzclose gzlib gzread gzwrite infback\
	inffast inflate inftrees trees uncompr zutil
ZFLAGS=-DHAVE_UNISTD_H -DHAVE_STDARG_H -I$ZLIB

# liblzma, configured down: LZMA1 and LZMA2 only (what .xz saves use; no
# BCJ filters, microlzma, lzip), no threads, no CLMUL or other
# processor's CRC, no unaligned reads (they are SSE2), the range
# decoder in C.
XZL=\
	common/tuklib_physmem liblzma/check/check liblzma/check/crc32_fast\
	liblzma/check/crc64_fast liblzma/check/sha256\
	liblzma/common/alone_decoder liblzma/common/alone_encoder\
	liblzma/common/auto_decoder liblzma/common/block_buffer_decoder\
	liblzma/common/block_buffer_encoder liblzma/common/block_decoder\
	liblzma/common/block_encoder liblzma/common/block_header_decoder\
	liblzma/common/block_header_encoder liblzma/common/block_util\
	liblzma/common/common liblzma/common/easy_buffer_encoder\
	liblzma/common/easy_decoder_memusage liblzma/common/easy_encoder\
	liblzma/common/easy_encoder_memusage liblzma/common/easy_preset\
	liblzma/common/file_info liblzma/common/filter_buffer_decoder\
	liblzma/common/filter_buffer_encoder liblzma/common/filter_common\
	liblzma/common/filter_decoder liblzma/common/filter_encoder\
	liblzma/common/filter_flags_decoder\
	liblzma/common/filter_flags_encoder\
	liblzma/common/hardware_physmem liblzma/common/index\
	liblzma/common/index_decoder liblzma/common/index_encoder\
	liblzma/common/index_hash liblzma/common/stream_buffer_decoder\
	liblzma/common/stream_buffer_encoder liblzma/common/stream_decoder\
	liblzma/common/stream_encoder liblzma/common/stream_flags_common\
	liblzma/common/stream_flags_decoder\
	liblzma/common/stream_flags_encoder\
	liblzma/common/string_conversion liblzma/common/vli_decoder\
	liblzma/common/vli_encoder liblzma/common/vli_size\
	liblzma/lz/lz_decoder liblzma/lz/lz_encoder liblzma/lz/lz_encoder_mf\
	liblzma/lzma/fastpos_table liblzma/lzma/lzma2_decoder\
	liblzma/lzma/lzma2_encoder liblzma/lzma/lzma_decoder\
	liblzma/lzma/lzma_encoder liblzma/lzma/lzma_encoder_optimum_fast\
	liblzma/lzma/lzma_encoder_optimum_normal\
	liblzma/lzma/lzma_encoder_presets liblzma/rangecoder/price_table
XZFLAGS=\
	-DHAVE_CHECK_CRC32 -DHAVE_CHECK_CRC64 -DHAVE_CHECK_SHA256\
	-DHAVE_DECODERS -DHAVE_DECODER_LZMA1 -DHAVE_DECODER_LZMA2\
	-DHAVE_ENCODERS -DHAVE_ENCODER_LZMA1 -DHAVE_ENCODER_LZMA2\
	-DHAVE_INTTYPES_H -DHAVE_MF_BT2 -DHAVE_MF_BT3 -DHAVE_MF_BT4\
	-DHAVE_MF_HC3 -DHAVE_MF_HC4 -DHAVE_STDBOOL_H -DHAVE_STDINT_H\
	-DHAVE_VISIBILITY'='0 -DHAVE__BOOL -DNDEBUG\
	'-DPACKAGE_BUGREPORT="xz@tukaani.org"' '-DPACKAGE_NAME="XZ Utils"'\
	'-DPACKAGE_URL="https://tukaani.org/xz/"'\
	-DLZMA_RANGE_DECODER_CONFIG'='0 -DTUKLIB_PHYSMEM_SYSCONF\
	-DTUKLIB_SYMBOL_PREFIX'='lzma_ -D_ALL_SOURCE -D_DARWIN_C_SOURCE\
	-D_GNU_SOURCE -D_NETBSD_SOURCE -D_OPENBSD_SOURCE\
	-D_POSIX_PTHREAD_SEMANTICS -D_TANDEM_SOURCE -D__EXTENSIONS__\
	-I$XZ/src/liblzma/api -I$XZ/src/liblzma/common\
	-I$XZ/src/liblzma/check -I$XZ/src/liblzma/lz\
	-I$XZ/src/liblzma/rangecoder -I$XZ/src/liblzma/lzma\
	-I$XZ/src/liblzma/delta -I$XZ/src/liblzma/simple -I$XZ/src/common
