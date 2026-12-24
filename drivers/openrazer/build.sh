# OpenRazer: four kernel modules, and a service of the user's session that
# apps (RazerGenie, Polychromatic) talk to. It is written in Python; what
# SplashOS does not have of its modules is in lib/, only for it.
prepare() {
    mkdir "$WORK/r"
    tar -xf "$DOWNLOADS/openrazer.tar.gz" -C "$WORK/r" --strip-components=1 --no-same-owner
    cp -r "$WORK/r/driver" "$SOURCE/"
    mkdir "$SOURCE/dbus"
    tar -xf "$DOWNLOADS/dbus_python.tar.gz" -C "$SOURCE/dbus" --strip-components=1 --no-same-owner

    lib=$ROOT/usr/lib/openrazer
    install -d "$lib" "$ROOT"/usr/lib/{udev/rules.d,systemd/user} "$ROOT"/usr/share/{dbus-1/services,openrazer}
    cp -r "$WORK/r/daemon/openrazer_daemon" "$lib/"
    for w in daemonize pyudev; do
        bsdtar -xf "$DOWNLOADS/$w.whl" -C "$lib" --no-same-owner
    done
    install -m644 "$WORK/r/daemon/run_openrazer_daemon.py" "$lib/"
    install -m644 "$WORK/r/daemon/resources/razer.conf" "$ROOT/usr/share/openrazer/razer.conf.example"

    # The name of its process, and a group that SplashOS has not. Its people
    # are in "video"; what is typed (the input devices) stays closed to them.
    sed -i -e '/^import setproctitle$/d' -e '/setproctitle\.setproctitle(/d' -e "s/getgrnam('plugdev')/getgrnam('video')/" "$lib/openrazer_daemon/daemon.py"
    sed -i 's/if self.EVENT_FILE_REGEX is not None and /&os.access(os.path.join(search_dir, event_file), os.R_OK) and /' "$lib/openrazer_daemon/hardware/device_base.py"
    sed 's/chgrp -R plugdev/chgrp -R video/' "$WORK/r/install_files/udev/razer_mount" > "$lib/razer_mount"
    sed -e '/GROUP:="plugdev"/d' -e "s|RUN+=\"razer_mount |RUN+=\"/bin/sh $DRIVER/root/usr/lib/openrazer/razer_mount |" "$WORK/r/install_files/udev/99-razer.rules" > "$ROOT/usr/lib/udev/rules.d/99-razer.rules"

    cat > "$ROOT/usr/lib/systemd/user/openrazer-daemon.service" <<EOF
[Unit]
Description=Razer devices

[Service]
Type=dbus
BusName=org.razer
Environment=PYTHONPATH=$DRIVER/root/usr/lib/openrazer:$DRIVER/python PYTHONDONTWRITEBYTECODE=1
ExecStart=/usr/bin/python3 $DRIVER/root/usr/lib/openrazer/run_openrazer_daemon.py -F
EOF
    cat > "$ROOT/usr/share/dbus-1/services/org.razer.service" <<'EOF'
[D-BUS Service]
Name=org.razer
Exec=/bin/false
SystemdService=openrazer-daemon.service
EOF
}

modules() {
    cp -r "$SOURCE/driver" "$WORK/m"
    make -C "/usr/lib/modules/$KERNEL/build" -j"$(nproc)" M="$WORK/m" modules
    strip -g "$WORK/m"/*.ko
    install -m644 "$WORK/m"/*.ko "$MODULES/"
}

# dbus-python is for one version of Python; an update of SplashOS can bring
# another one
python() {
    if ! PYTHONPATH=$DRIVER/python python3 -c 'import dbus.mainloop.glib' 2> /dev/null; then
        rm -rf "$DRIVER/python"
        cp -r "$SOURCE/dbus" "$WORK/dbus"
        meson setup "$WORK/b" "$WORK/dbus" --prefix="$WORK/i" -Dtests=false -Ddoc=false -Dpython.purelibdir="$DRIVER/python" -Dpython.platlibdir="$DRIVER/python"
        ninja -C "$WORK/b" install
    fi
}

start() {
    python
    udevadm trigger --action=add --subsystem-match=hid --settle
}

stop() {
    true
}

"$1"
