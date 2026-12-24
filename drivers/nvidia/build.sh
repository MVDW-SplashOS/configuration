# NVIDIA's driver: its kernel modules, compiled here, and its libraries next
# to Mesa's (libglvnd finds the one for the card). nvidia_580 uses this file
# too: cards before the GeForce 16 need the modules that are not open.
case "$VERSION" in
    580.*) kernel=kernel ;;
    *) kernel=kernel-open ;;
esac

prepare() {
    sh "$DOWNLOADS/nvidia.run" --extract-only --target "$WORK/n"
    cd "$WORK/n"
    cp -r $kernel/. "$SOURCE"

    # A folder of its own, that ldconfig knows. Not in it: libglvnd (is in
    # SplashOS), what is for the X server, and what needs GTK 2 or 3.
    lib=$DRIVER/lib
    install -d "$PWD/lib"
    for f in lib*.so.*; do
        case $f in
            libEGL.so.* | libGL.so.* | libGLX.so.* | libGLdispatch.so.* | libOpenGL.so.* | libGLESv1_CM.so.* | libGLESv2.so.*) ;;
            libglxserver* | libnvidia-gtk* | libnvidia-wayland-client* | libvdpau* | libnvidia-vksc*) ;;
            *) install -m755 "$f" lib/ ;;
        esac
    done
    mv lib "$ROOT/../lib"
    ldconfig -n "$ROOT/../lib"
    ln -sf libcuda.so.1 "$ROOT/../lib/libcuda.so"
    install -d "$ROOT"/etc/{ld.so.conf.d,modprobe.d,OpenCL/vendors} "$ROOT"/usr/{bin,lib/{gbm,vdpau,udev/rules.d}} \
        "$ROOT"/usr/share/{glvnd/egl_vendor.d,egl/egl_external_platform.d,vulkan/{icd.d,implicit_layer.d},nvidia}
    echo "$lib" > "$ROOT/etc/ld.so.conf.d/nvidia.conf"
    ln -s "$lib/libnvidia-allocator.so.$VERSION" "$ROOT/usr/lib/gbm/nvidia-drm_gbm.so"
    install -m755 libvdpau_nvidia.so.$VERSION "$ROOT/usr/lib/vdpau/libvdpau_nvidia.so.1"

    install -m644 10_nvidia.json "$ROOT/usr/share/glvnd/egl_vendor.d/"
    for f in *_nvidia_wayland*.json *_nvidia_gbm.json *_nvidia_x*.json; do
        [ ! -e "$f" ] || install -m644 "$f" "$ROOT/usr/share/egl/egl_external_platform.d/"
    done
    install -m644 nvidia_icd.json "$ROOT/usr/share/vulkan/icd.d/"
    install -m644 nvidia_layers.json "$ROOT/usr/share/vulkan/implicit_layer.d/"
    install -m644 nvidia.icd "$ROOT/etc/OpenCL/vendors/"
    install -m644 nvidia-application-profiles-* nvoptix.bin "$ROOT/usr/share/nvidia/"

    # the firmware is asked for by version
    install -d "$ROOT/usr/lib/firmware/nvidia/$VERSION"
    install -m644 firmware/*.bin "$ROOT/usr/lib/firmware/nvidia/$VERSION/"

    install -m755 nvidia-smi nvidia-debugdump nvidia-bug-report.sh "$ROOT/usr/bin/"
    # makes the device files when a program asks for the card
    install -m4755 nvidia-modprobe "$ROOT/usr/bin/"

    echo "options nvidia-drm modeset=1 fbdev=1" > "$ROOT/etc/modprobe.d/nvidia.conf"
    # laptops: the card sleeps when nothing uses it
    cat > "$ROOT/usr/lib/udev/rules.d/80-nvidia-pm.rules" <<'EOF'
ACTION=="add|bind", SUBSYSTEM=="pci", DRIVERS=="nvidia", ATTR{vendor}=="0x10de", ATTR{class}=="0x03[0-9]*", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="unbind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x03[0-9]*", TEST=="power/control", ATTR{power/control}="on"
EOF

    # The open modules keep the memory of the card over sleep by themselves.
    if [ $kernel = kernel ]; then
        echo "options nvidia NVreg_PreserveVideoMemoryAllocations=1 NVreg_TemporaryFilePath=/var/tmp" >> "$ROOT/etc/modprobe.d/nvidia.conf"
        install -m755 systemd/nvidia-sleep.sh "$ROOT/usr/bin/"
        units=$ROOT/usr/lib/systemd/system
        for s in suspend hibernate; do
            install -Dm644 systemd/system/nvidia-$s.service "$units/nvidia-$s.service"
            install -d "$ROOT/etc/systemd/system/systemd-$s.service.wants"
            ln -s /usr/lib/systemd/system/nvidia-$s.service "$ROOT/etc/systemd/system/systemd-$s.service.wants/"
        done
        install -Dm755 systemd/system-sleep/nvidia "$ROOT/usr/lib/systemd/system-sleep/nvidia"
    fi

    # Apps have the driver in their sandbox. Without it they still work, but
    # slowly; Flatpak gets it with the next update then.
    flatpak install --system --noninteractive splashos \
        "runtime/org.freedesktop.Platform.GL.nvidia-${VERSION//./-}/x86_64/1.4" || true
}

modules() {
    cp -r "$SOURCE/." "$WORK/m"
    make -C "$WORK/m" -j"$(nproc)" SYSSRC="/usr/lib/modules/$KERNEL/build" SYSOUT="/usr/lib/modules/$KERNEL/build" modules
    strip -g "$WORK"/m/*.ko
    install -m644 "$WORK"/m/nvidia*.ko "$MODULES/"
}

start() {
    nvidia-modprobe -c 0 -u || true
}

stop() { :; }

"$1"
