# Broadcom's own Wi-Fi driver: one compiled file and the source around it. The
# patches make it work with newer kernels; they are those of Arch Linux
# (packages/broadcom-wl-dkms).
prepare() {
    tar -xf "$DOWNLOADS/broadcom-wl.tar.gz" -C "$SOURCE" --no-same-owner
    here=$PWD
    cd "$SOURCE"
    for p in "$here"/recipe/*.patch; do
        patch -Np1 --no-backup-if-mismatch < "$p"
    done
    sed -i '/BRCM_WLAN_IFNAME/s/eth/wlan/' src/wl/sys/wl_linux.c
    sed -i '/GE_49 :=/s|:= .*|:= 1|' Makefile
}

modules() {
    cp -r "$SOURCE" "$WORK/m"
    # the compiled file is linked in from its real place
    sed -i "/ldflags-y/s|\$(src)/lib|$WORK/m/lib|" "$WORK/m/Makefile"
    make -C "/usr/lib/modules/$KERNEL/build" -j"$(nproc)" M="$WORK/m" KCFLAGS=-Wno-error modules
    strip -g "$WORK/m/wl.ko"
    install -m644 "$WORK/m/wl.ko" "$MODULES/"
}

# The kernel's own drivers take the device too, and without their firmware
# nothing comes of it. They stay, as some Ethernet cards need them: only this
# device changes hands.
devices() {
    for d in /sys/bus/pci/devices/*; do
        case "$(cat "$d/vendor") $(cat "$d/class")" in
            "0x14e4 0x0280"*) echo "${d##*/}" ;;
        esac
    done
}

start() {
    for d in $(devices); do
        driver=$(readlink "/sys/bus/pci/devices/$d/driver" || true)
        case ${driver##*/} in
            b43-pci-bridge | bcma-pci-bridge)
                echo "$d" > "/sys/bus/pci/devices/$d/driver/unbind"
                echo "$d" > /sys/bus/pci/drivers/wl/bind
                ;;
        esac
    done
}

stop() {
    modprobe -r wl
    for d in $(devices); do
        echo "$d" > /sys/bus/pci/drivers_probe || true
    done
}

"$1"
