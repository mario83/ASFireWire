# Orpheus panel bitmaps

ASFW draws the classic Orpheus panel from the original control-panel images.
Copy them from an installer you already have. ASFW reads the result from:

```
~/Library/Application Support/ASFW/OrpheusVendor
```

## Extract

```sh
tools/orpheus-art/extract.sh ~/Downloads/Orpheus.dmg
```

The same command accepts the `.pkg` inside the disk image, or an `Orpheus.app`
(including `/Applications/Prism Sound/Orpheus.app`, which is the default when
no path is given).

Only the panel images are copied (`bmp`, `gif`, `png`, `icns`). The HTML
manual is not. Restart ASFW after the copy.

To fill a local checkout instead of Application Support:

```sh
tools/orpheus-art/extract.sh --dest ASFW/Resources/OrpheusVendor ~/Downloads/Orpheus.dmg
```
