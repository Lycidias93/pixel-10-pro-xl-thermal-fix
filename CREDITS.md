# Credits

**Pixel Thermal & Memory Control V3** is co-maintained by **Harish / Codecity001** and **Lycidias93**.

## Contributors & Technical Input

- **Harish / Codecity001** — V3 architecture, Pixel 11 (Tensor G6) `HotHysteresis` / `MaxReleaseStep` recovery controls, Outdoor Thermal profiles, ZRAM 100% / `vm.page-cluster=0` / LMKD live-reload controls, volume-button menus, OTA auto-revalidation, Bootguard, and hardware verification.
- **Lycidias93** — prior V2 work, maintenance, and verification on previous Pixel models (Pixel 9 / Pixel 10 series).
- **Allen Chang** — Canary/device stock Thermal evidence, Outdoor profile feedback, and manager/Action UX input.
- **JoshuaDoes / pTune** — ZRAM 100% technical concepts, `mmd` timing/writeback behavior, and `resetprop` guidance adapted into this module's independent memory controls.

## Thermal Profile Inspiration

Earlier Pixel thermal-mod research informed the `VIRTUAL-SKIN` Outdoor threshold approach:

- **nokia5700black** — Pixel 9 Pro XL thermal-throttling mod inspiration.
- **JohnTheFarm3r** — Pixel 9 Pro XL thermal-throttling modifier inspiration.
- **Rana260492** — Pixel 9 Pro XL Android 15/16 thermal-throttling modifier inspiration.

Reference threads:
- https://xdaforums.com/t/mod-thermal-throttling-modifier-pixel-9-pro-xl.4690006/
- https://xdaforums.com/t/mod-throttling-mod-for-march-15-16-android-9-pro-xl.4735878/
