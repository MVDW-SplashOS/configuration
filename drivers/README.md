# Drivers that are installed later

Drivers that are not in the SplashOS image, because of their size or their
license. Settings → Devices offers one when it finds the hardware for it.
A push to `main` publishes them as `https://syspkg.splashos.com/drivers/`:

- `index.json`: all drivers (`make_index.py`), signed in `index.json.sig` with
  the secret `SPLASHOS_DRIVERS_KEY`. The public half is `data/drivers.pem` in
  SplashSettings, so another key means another image.
- `NAME/NAME-VERSION-SUM.tar.gz`: the recipe, which is everything in `NAME/` here
  but `driver.yml`.

The drivers themselves are not here: every computer gets them from their
makers, as their licenses ask, and checks them against the checksum here.
A file that is already on a USB stick or in Downloads, with the same size and
checksum, is used instead of a download: a Wi-Fi card can need its driver first.

SplashSettings also has the list and the recipes, for a computer without a
connection. Refresh that copy after a change here:
`python3 make_index.py ../../SplashSettings/data/drivers` (empty it first).

`devices.txt` in a folder is a list of ids for `devices_file`, not part of the
recipe.

`NAME/driver.yml`:

| Key | |
|---|---|
| `title`, `maker`, `about`, `license` | what Settings shows |
| `version` | another one is offered as an update |
| `fits` | the hardware: `bus` (`pci`, `usb`), `vendor`, `class` (its start), `devices` or `devices_file` (a file with ids); without devices all of the vendor |
| `modules` | the kernel modules to load; the recipe has to make all of them |
| `instead` | kernel modules that stay out while this driver is used. SplashOS asks for `nouveau` (`splashos-drivers.conf` in SplashSettings) |
| `restart` | it starts with the next start of the computer |
| `space` | bytes on the disk while installing |
| `downloads` | `url`, `name`, `sha256`, `size` |

`NAME/build.sh PART` runs as root with `bash -e` in the folder of the driver:

- `prepare`: from `$DOWNLOADS`, fill `$ROOT` (is linked into `/`; files of
  SplashOS cannot be replaced) and `$SOURCE` (is kept, to compile again).
- `modules`: from `$SOURCE`, compile for `$KERNEL` and put the `.ko` files in
  `$MODULES`. Runs again after an update of SplashOS with another kernel.
- `start`, `stop`: after the modules were loaded, before they are taken out.

The folder is not in its place yet during `prepare`: `$DRIVER` is where it
will be. There are also `$VERSION` and `$WORK`, an empty folder that is thrown away.
