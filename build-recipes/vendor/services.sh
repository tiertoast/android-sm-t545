set -eu
mkdir -p built/{bin,sensors/{bin,lib64}}
cc=(aarch64-linux-android34-clang -O2 -DANDROID -Wl,--as-needed)
qr=(-Iqrtr/include -Iqrtr/src -Iqrtr/lib qrtr/lib/*.c)
"${cc[@]}" -static "${qr[@]}" rmtfs/{qmi_rmtfs,rmtfs,rproc,sharedmem,storage,util}.c -o built/bin/t545-rmtfs
"${cc[@]}" -static "${qr[@]}" tqftpserv/{tqftpserv,translate}.c -o built/bin/t545-tqftpserv
"${cc[@]}" -Ihexagonrpc/include -shared -fPIC -Wl,-soname,libhexagonrpc.so hexagonrpc/libhexagonrpc/{,interface/}*.c -o built/sensors/lib64/libhexagonrpc.so
"${cc[@]}" -Ihexagonrpc/include hexagonrpc/hexagonrpcd/{,interface/}*.c -Lbuilt/sensors/lib64 -lhexagonrpc -o built/sensors/bin/t545-hexagonrpcd
