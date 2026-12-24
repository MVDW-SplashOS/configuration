# HP's plug-in for hplip: a library for the printers that want their pages
# compressed in a way of their own, and what some of them have to be sent
# every time they are switched on. It has to be of the version of hplip that
# is in SplashOS.
prepare() {
    sh "$DOWNLOADS/plugin.run" --noexec --keep --target "$WORK/p"
    home=$ROOT/usr/share/hplip
    install -d "$home/prnt/plugins" "$home/data/firmware" "$home/data/plugins" "$ROOT"/{etc,var/lib}/hp "$ROOT/usr/lib/udev/rules.d"
    install -m755 "$WORK/p/lj-x86_64.so" "$home/prnt/plugins/lj.so"
    install -m644 "$WORK/p/license.txt" "$home/data/plugins/"
    for f in "$WORK"/p/hp_laserjet_*.fw.gz; do
        gunzip -c "$f" > "$home/data/firmware/$(basename "$f" .fw.gz)"
    done

    # read by hpcups: where it is, and that both are of one version
    v=${VERSION%-*}
    printf '[hplip]\nversion=%s\n\n[dirs]\nhome=/usr/share/hplip\n' "$v" > "$ROOT/etc/hp/hplip.conf"
    printf '[plugin]\ninstalled = 1\neula = 1\nversion = %s\n' "$v" > "$ROOT/var/lib/hp/hplip.state"

    cat > "$ROOT/usr/lib/udev/rules.d/99-hplip-plugin.rules" <<EOF
ACTION=="add", SUBSYSTEM=="usbmisc", KERNEL=="lp*", ATTRS{idVendor}=="03f0", RUN+="/usr/bin/systemd-run --no-block --collect /bin/bash $DRIVER/root/usr/share/hplip/wake %k"
EOF
    cat > "$home/wake" <<'EOF'
# wake lp0: what this printer needs before it can print. It says "FWVER" when
# it has it already.
dev=/sys/class/usbmisc/$1/device
here=${0%/*}/data/firmware
case $(cat "$dev/../idProduct") in
    0517) f=hp_laserjet_1000 ;;
    1317) f=hp_laserjet_1005_series ;;
    4117) f=hp_laserjet_1018 ;;
    2b17) f=hp_laserjet_1020 ;;
    3d17) f=hp_laserjet_p1005 ;;
    3e17) f=hp_laserjet_p1006 ;;
    4817) f=hp_laserjet_p1007 ;;
    4917) f=hp_laserjet_p1008 ;;
    3f17) f=hp_laserjet_p1505 ;;
    092a) f=hp_laserjet_professional_p1566 ;;
    *) exit 0 ;;
esac
grep -q FWVER "$dev/ieee1284_id" || cat "$here/$f" > "/dev/usb/$1"
EOF
}

start() {
    for l in /sys/class/usbmisc/lp*; do
        [ -e "$l" ] || continue
        if grep -qx 03f0 "$l/device/../idVendor"; then
            timeout 60 bash "$DRIVER/root/usr/share/hplip/wake" "${l##*/}" || true
        fi
    done
}

stop() {
    true
}

"$1"
