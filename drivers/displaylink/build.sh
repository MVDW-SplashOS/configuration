# DisplayLink: evdi, a kernel module for monitors that are not there, and
# Synaptics' service that sends their picture over USB. evdi is the one that
# comes with the service.
prepare() {
    bsdtar -xf "$DOWNLOADS/displaylink.zip" -C "$WORK" --no-same-owner
    sh "$WORK"/run/displaylink-driver-*.run --noexec --keep --target "$WORK/dl"
    cd "$WORK/dl"
    mkdir evdi
    tar -xf evdi.tar.gz -C evdi --no-same-owner
    cp -r evdi/module "$SOURCE/"

    to=$ROOT/usr/lib/displaylink
    make -C evdi/library
    install -d "$to"
    install -m755 evdi/library/libevdi.so.1.* "$to/libevdi.so.1"
    install -m755 x64-ubuntu-1604/DisplayLinkManager "$to/"
    # looked for next to it: SplashOS has it
    ln -s /usr/lib/libusb-1.0.so.0 "$to/libusb-1.0.so.0"
    install -m644 ./*.spkg LICENSE 3rd_party_licences.txt "$to/"

    install -d "$ROOT"/usr/lib/{systemd/system,udev/rules.d}
    cat > "$ROOT/usr/lib/systemd/system/displaylink-driver.service" <<EOF
[Unit]
Description=DisplayLink monitors
After=display-manager.service

[Service]
ExecStart=$DRIVER/root/usr/lib/displaylink/DisplayLinkManager
WorkingDirectory=$DRIVER/root/usr/lib/displaylink
LogsDirectory=displaylink
Restart=always
RestartSec=5
EOF
    # only while something with DisplayLink is connected
    cat > "$ROOT/usr/lib/udev/rules.d/99-displaylink.rules" <<'EOF'
ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="17e9", TAG+="systemd", ENV{SYSTEMD_WANTS}+="displaylink-driver.service"
EOF
}

modules() {
    cp -r "$SOURCE/module" "$WORK/m"
    make -C "/usr/lib/modules/$KERNEL/build" -j"$(nproc)" M="$WORK/m" modules
    strip -g "$WORK/m/evdi.ko"
    install -m644 "$WORK/m/evdi.ko" "$MODULES/"
}

start() {
    if grep -qsx 17e9 /sys/bus/usb/devices/*/idVendor; then
        systemctl start --no-block displaylink-driver.service
    fi
}

stop() {
    systemctl stop displaylink-driver.service
}

"$1"
