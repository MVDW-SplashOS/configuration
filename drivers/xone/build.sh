# xone: controllers through the Xbox Wireless Adapter. Only the adapter: a
# controller on a cable keeps the kernel's xpad.
prepare() {
    tar -xf "$DOWNLOADS/xone.tar.gz" -C "$SOURCE" --strip-components=1 --no-same-owner
    fw=$ROOT/usr/lib/firmware
    install -d "$fw" "$ROOT/usr/lib/udev/rules.d" "$ROOT/usr/lib/udev/xone"
    for id in 02e6 02fe 02f9 091e; do
        mkdir "$WORK/$id"
        bsdtar -xf "$DOWNLOADS/$id.cab" -C "$WORK/$id" --no-same-owner
        case $id in
            02f9) f=FW_ACC_CL.bin ;;
            091e) f=FW_ACC_BR.bin ;;
            *) f=FW_ACC_00U.bin ;;
        esac
        install -m644 "$WORK/$id/$f" "$fw/xone_dongle_$id.bin"
    done
    # The adapter has the chip of a Wi-Fi stick, and the kernel's mt76x2u takes
    # it for one. That driver stays, for real ones: it gives this one back.
    cat > "$ROOT/usr/lib/udev/rules.d/99-xone.rules" <<EOF
ACTION=="bind", SUBSYSTEM=="usb", DRIVER=="mt76x2u", ENV{DEVTYPE}=="usb_interface", ATTRS{idVendor}=="045e", RUN+="/bin/bash $DRIVER/root/usr/lib/udev/xone/take %k"
EOF
    cat > "$ROOT/usr/lib/udev/xone/take" <<'EOF'
# take INTERFACE ("1-2:1.0"): from mt76x2u to xone
modprobe xone_dongle
echo "$1" > /sys/bus/usb/drivers/mt76x2u/unbind
echo "$1" > /sys/bus/usb/drivers/xone-dongle/bind
EOF
}

modules() {
    cp -r "$SOURCE" "$WORK/m"
    make -C "/usr/lib/modules/$KERNEL/build" -j"$(nproc)" M="$WORK/m" XONE_WIRED=0 modules
    strip -g "$WORK/m"/*.ko
    install -m644 "$WORK/m"/*.ko "$MODULES/"
}

start() {
    for i in /sys/bus/usb/drivers/mt76x2u/*:*; do
        [ -e "$i" ] || continue
        if grep -qx 045e "$i/../idVendor"; then
            bash "$DRIVER/root/usr/lib/udev/xone/take" "${i##*/}"
        fi
    done
}

stop() {
    # those that use the others first
    modprobe -r xone_dongle xone_gip_gamepad xone_gip_headset xone_gip_chatpad xone_gip_madcatz_strat xone_gip_madcatz_glam xone_gip_pdp_jaguar xone_gip
}

"$1"
