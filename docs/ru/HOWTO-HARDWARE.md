[English](../HOWTO-HARDWARE.md) · **Русский**

# Как это сделано: команды, детали, смещения

Срез **28.11.2026**, один тестовый телефон. Причины и итоги простыми словами — в [описании оборудования](HARDWARE.md). Здесь — то, что нужно, чтобы повторить. Сами скрипты лежат в `device/rosemary/` без изменений относительно установленных на телефоне.

## Что здесь есть и чего нет

Есть: надстройка, поднимающая оборудование на уже загруженной Ubuntu Touch, без перепрошивки.

**Нет базового слоя**, без него скрипты не запустятся:

- лабораторного boot-образа (он же даёт root через `sudo -n`, каталог `/run/pocojban-probe/` с копией свойств Android и помощник `start-usb-adb`);
- настройки LXC-контейнера `android` и службы `lxc-android-config`, создающей cgroup `pocojban-android`;
- инструкции по установке rootfs.

Это не установщик. Команды выполняются от root на тестовом телефоне, восстановление которого вы умеете делать. Имена вида `AUDIO-LIVE-448` в комментариях — частные журналы тестов, они не опубликованы.

## Точное оборудование и версии

| Что | Значение |
|---|---|
| Модель | POCO M5s `2207117BPG`, device `rosemary` |
| SoC | MediaTek, платформа `mt6785` (cpuinfo: MT6785V/CD) |
| Прошивка vendor | `POCO/rosemary_p_global/rosemary:12/SP1A.210812.016/V14.0.17.0.TFFMIXM:user/release-keys` (Android 12, VNDK 31) |
| Ubuntu Touch | на базе Ubuntu 24.04.5, канал daily; Halium 12 |
| Ядро на телефоне | `4.19.325-cip136-st20` |
| Исходники ядра | [LineageOS/android_kernel_xiaomi_mt6785](https://github.com/LineageOS/android_kernel_xiaomi_mt6785), ревизия `30485853fa89e394dbc3852b1e79c11a8b74f28c`; компилятор clang r416183b |
| Звуковая карта | `mt6785-mt6359` |
| Усилители динамиков | Awinic aw87xxx, I2C `9-0058`, `9-005b` |
| Тачскрин | `fts`, I2C `0-0038` |
| Датчики | `bmi220` (акселерометр и гироскоп), `qmc6308` (компас), `bu27030nuc` (свет), `sx932x` (SAR) |
| Вибромотор | Awinic `aw8622`, `/sys/devices/platform/aw8622` |
| Камерные сенсоры (I2C) | `2-001a` main, `4-0010` main two, `2-003a` main three, `4-002d` sub, `4-0021` sub two |
| Зарядка | `ln8000` (`7-0051`), `bq2597x-standalone` (`7-0065`) |
| NFC | `3-0008` (не проверялся) |
| Bluetooth и GPS | MediaTek connsys: `/dev/stpbt`, `/dev/stpgps` |

Контрольные суммы файлов, к которым привязаны правки. Другая сумма — другая прошивка: смещения нужно искать заново.

| Файл | SHA-256 |
|---|---|
| `/android/vendor/lib64/libpowerhal.so` | `0ae4d1135cb4cab6359cb0bf4b5ddc8cd3117aee17d00482b34110b1f7a04713` |
| `/android/system/lib/libaudioclient.so` | `d2212389180360bd6a528db4b04b055477e9b8f81324a4f3396380988d36e937` |
| `/android/system/lib64/libaudioclient.so` | `bd33dd0c5192bafee8c17be65349762d2b88327a2b811ad427808620ca8227e3` |
| `/android/vendor/etc/aurisys_config.xml` | `9b1ee714b6ec2f737987b45434606aabf6ba2f209b3adaa4946781ce038993d3` |
| `/usr/lib/aarch64-linux-gnu/libmir1client.so.9` | `ce6c72446db738a4d841ad6fa63e32969dbc659f265cad93aba5a3d76399924b` |

## Две бинарные правки

Файлы на разделах не меняются: исправленная копия монтируется поверх до перезагрузки.

### libpowerhal.so: поток занимал целое ядро

Поток `mtkScnHandler` вызывает `checkFPSupdate` (адрес `0x23a28`) в цикле (начало `0x2eaac`). Функция читает fpsgo, которого в этом ядре нет, и сразу возвращается. Вызов заменён на `sleep(3600)` через PLT (`sleep@plt`, `0x40140`).

| Смещение в файле | Было | Стало |
|---|---|---|
| `0x2EAD4` | `e00313aa 86450094` (`mov x0, x19; bl checkFPSupdate`) | `00c28152 9a450094` (`mov w0, #3600; bl sleep`) |

Скрипт: [patch-powerhal.py](../../device/rosemary/runtime/patch-powerhal.py). Он проверяет SHA-256 всего файла и старые байты и не трогает неизвестную библиотеку. Копия монтируется **внутри** контейнера: монтирование на стороне хоста контейнер не видит. Применяет [camera-bringup.sh](../../device/rosemary/runtime/camera-bringup.sh). Проверка: у процесса `mtkpower` 0 тиков CPU за 10 с, фото снимаются.

### libaudioclient.so (32 бита): запись видео висела

`camera_service` бесконечно ждал AudioFlinger. Функция `_ZN7android11AudioSystem17get_audio_flingerEv` (Thumb) заменяется на возврат пустого указателя:

```text
00 21 01 60 70 47      movs r1, #0 ; str r1, [r0] ; bx lr
```

Смещение не зашито: [patch-audioclient.py](../../device/rosemary/runtime/patch-audioclient.py) ищет функцию по символу в `.dynsym`. Тот же приём, что в [Halium/hybris-patches PR 84](https://github.com/Halium/hybris-patches/pull/84).

## Подсистемы

### Звук — [audio-bringup.sh](../../device/rosemary/runtime/audio-bringup.sh)

Запись видео зависала, если во время неё играл любой звук (щелчок, уведомление): захват умирал с `start error` из `libtinyalsa`, `stop` не возвращался. Лечение до старта аудио-HAL: `amixer -c0 cset name=dsp_captureul1_default_en off` и то же для `dsp_captureraw_default_en` (захват не идёт через неработающий DSP). Проверка: тестовая запись 15 с и `paplay` посередине; звуковая дорожка должна быть той же длины, что и видео.

1. Разрешить в cgroup `c 116:* rwm`, создать узлы `/dev/snd/*` в контейнере (владелец `1000:1000`).
2. `libmisound.so` роняла PulseAudio (heap corruption). В копии `aurisys_config.xml` библиотека `misound` заменена на `mtk_bessound`; копия монтируется в mount namespace процесса init (`nsenter -t 1 -m`).
3. Маршруты на оба динамика, для `DL1`, `DL2`, `DL3`:

   ```sh
   for dl in DL1 DL2 DL3; do
     for ch in "1 1" "2 2" "3 1" "4 2"; do
       set -- $ch
       amixer -q -c0 cset name="ADDA_DL_CH$1 ${dl}_CH$2" on
     done
   done
   ```

   CH1/CH2 — верхний динамик, CH3/CH4 — нижний (проверено микрофонами).
4. Треск: `module-droid-discover` отключает deep buffer. В копии `/etc/pulse/touch.pa` он заменён на `module-droid-card-30 voice_virtual_stream=true` и `module-droid-hidl helper=false`, затем `pactl set-default-sink sink.deep_buffer`.

Замер: тон 1 кГц, запись микрофоном, разрывы за 3 с — старый выход 11–42, deep buffer 0.

Грабли: выгрузка droid-card на ходу роняет PulseAudio; `set-sink-port` на deep buffer не реализован; прямой `aplay -D hw:0,0` перезагружал телефон.

### Датчики — [sensors-bringup.sh](../../device/rosemary/runtime/sensors-bringup.sh)

- Узлы `/dev/sensorlist`, `/dev/m_*_misc`, `/dev/hwmsensor`, `/dev/hf_manager` в контейнер.
- Каталоги `/sys/devices/…` для `m_*_misc` перемонтировать на запись внутри контейнера.
- `/sys/class/sensor/m_mag_misc/maglibinfo`: `chown 1000`, режим `644` — иначе компас всегда 0.
- `/sys/class/sensor/*/*cali`: `chmod u+rw` — иначе датчик света молчит.
- Запуск `android.hardware.sensors@2.0-service.multihal-mediatek` и перезапуск `sensorfwd`.

**Заводская калибровка** (данные конкретного телефона, в репозиторий не кладутся). Сначала сделайте защищённую копию заводских разделов: рядом лежит IMEI, потеря этих данных не восстанавливается. Из **копии** (не монтируя разделы) возьмите `nvcfg:/sensor/*.json`, `qst.json` в `pocojban-hardware/calibration/sensor/`. Скрипт кладёт их в `tmpfs` на `/mnt/vendor/nvcfg/sensor` контейнера.

Приближение (не работает, опыт для продолжения): `persist:/audio/us_cal_v2` это 448 байт текстом `0x.. 0x..`; они пишутся в регулятор ALSA `Ultrasound Calibration Ext Data`, после чего `/sys/elliptic/engine/calibration_v2` перестаёт быть `0xdeadbeef`. Скрипт делает это и передаёт `/dev/elliptic*`, только если положить файл в `calibration/us_cal_v2`. Итог опыта: SCP запускает ультразвук (`mtk_scp_ultra_engine_state_set`), приходит одно событие «далеко», на руку реакции нет.

Проверка: [sensor-check.sh](../../device/rosemary/runtime/sensor-check.sh) `10`. Компас калибруется «восьмёркой» только пока работает эта проверка или приложение.

### Вибрация — [vibrator-bringup.sh](../../device/rosemary/runtime/vibrator-bringup.sh)

`echo 1 > /sys/devices/platform/aw8622/load_wavefile_ctrl`, затем HAL `/vendor/bin/hw/android.hardware.vibrator-service.mediatek`. Службе `hfd-service` задано `HFD_VIBRATOR_IMPL=binder-aidl` и свой `gbinder.conf` с `ApiLevel = 31`.

### Тачскрин и экран — [hardware-boot.sh](../../device/rosemary/runtime/hardware-boot.sh)

- Пробуждение двойным касанием: `echo 1 > /sys/bus/i2c/devices/0-0038/fts_gesture_mode`.
- Выключение панели: передать в контейнер `/dev/graphics/fb0` (`c 29:0`, `chown 1000:1003`, `660`).
- zram: `lz4`, 1 ГБ.

### Сон — [autosleep.py](../../device/rosemary/runtime/autosleep.py)

В ядре нет `/sys/power/autosleep`. Служба пишет `mem` в `/sys/power/state` после 30 с без причин бодрствовать и использует `/sys/power/wakeup_count`, чтобы не потерять событие. Ключ `--on-usb` разрешает сон с кабелем (для проверки). Расход батареи: [drain-log.py](../../device/rosemary/runtime/drain-log.py) (замер ещё не проводился). Перепроверка условий после чтения `wakeup_count` добавлена после аппаратного теста сна и проверена только модульными тестами.

### Bluetooth — [build-modules.sh](../../device/rosemary/bluetooth/build-modules.sh), [bt-bringup.sh](../../device/rosemary/runtime/bt-bringup.sh)

В ядре выключены `CONFIG_BT` и `RFKILL`. Модули собираются отдельно (в Linux/WSL): `ecdh_generic rfkill bluetooth hci_vhci rfcomm bnep hidp`.

Скрипт сборки ждёт в `$HOME/.cache/pocojban` (или `POCOJBAN_CACHE`) три каталога: `kernel-source-037` (ревизия ядра выше), `kernel-build-037-linkcheck` (`.config`, равный `/proc/config.gz` телефона, и `Module.symvers` той же сборки), `config-003-20261118/clang-r416183b`.

```sh
sh device/rosemary/bluetooth/build-modules.sh out
```

Патч [no-sync-train.patch](../../device/rosemary/bluetooth/no-sync-train.patch): контроллер объявляет Synchronization Train, но отвечает «Unknown HCI Command» и срывает инициализацию `hci0`.

На телефоне: `/dev/stpbt` (`chown 1002`), свойства `persist.vendor.connsys.chipid=0x6785`, `vendor.connsys.driver.ready=yes`, `vendor.service.nvram_init=Ready`, HAL `android.hardware.bluetooth@1.1-service-mediatek` от uid 1002, затем `bluebinder` и `bluetooth`. NV-разделы не монтируются.

### GPS — [gps-bringup.sh](../../device/rosemary/runtime/gps-bringup.sh)

`/dev/stpgps` (`chown 1021`), каталог `/data/vendor/gps`, `/vendor/bin/mnld` и `android.hardware.gnss-service.mediatek` от uid 1021, затем `lomiri-location-service`. Проверка под открытым небом: [gps-check.sh](../../device/rosemary/runtime/gps-check.sh) `120` печатает только число позиций и точность, без координат.

### Камера и видео — [media-bringup.sh](../../device/rosemary/runtime/media-bringup.sh), [camera-bringup.sh](../../device/rosemary/runtime/camera-bringup.sh)

Порядок: media, затем camera.

- Узлы камеры, ISP, VCU и видеокодека в контейнер; `/dev/ion` 666; хостовый `/dev/binderfs/binder` — пользователю `phablet`.
- Кодеки: `omx`, `c2@1.2-mediatek-64b`, `mediaswcodec`, `vpud` (без `vpud` аппаратный кодировщик отвечает EPERM). C2 иногда падает при старте, поэтому `Restart=on-failure`.
- AppArmor-метки для media-hub: [aa-label-service.py](../../device/rosemary/runtime/aa-label-service.py) (в ядре нет посредничества AppArmor в D-Bus).
- Микрофон при записи: FIFO `/dev/socket/micshm` хоста и контейнера связать `mount --bind`; буфер 512 КБ (`F_SETPIPE_SZ` = 1031) держит [micshm-buffer.py](../../device/rosemary/runtime/micshm-buffer.py).
- Синхронность звука: приложение пишет в канал с нажатия записи, а служба читает на ~1,2 с позже (`beginConfigureStreams`). В `logcat` к первому видеокадру (`MPEG4Writer: Video media time stamp: 0`) звук был уже на 1,54 с. Тот же `micshm-buffer.py` по `FIONREAD` ловит первое чтение из переполнившегося канала и выбрасывает остаток (113–130 КБ). Замер дорожек видео/звук: было 3,53/4,95 с, стало 3,53/3,63 с.
- Камера: `mtkpower`, `camerahalserver`, `minimediaservice`, `camera_service`.
- Первый снимок после включения без TEE зависает: ядро в `m4u_sec_init` ждёт защищённую среду (`teec_initialize_context` падал через ~11,5 с, а сторож камеры убивает HAL на 10-й). Лечится запуском TEE, а не пробным снимком: [tee-bringup.sh](../../device/rosemary/runtime/tee-bringup.sh).

### TEE (Microtrust beanpod) — [tee-bringup.sh](../../device/rosemary/runtime/tee-bringup.sh)

- Устройства в контейнер: `/dev/isee_tee0`, `teei_client`, `teei_config`, `teei_fp`, `tz_vfs`, `ut_keymaster` (владелец `system`). Узел RPMB не даётся.
- Каталоги `/data/vendor/thh/*` как в штатном `microtrust.rc`; `/data` контейнера в памяти, поэтому хранилище TEE после перезагрузки пустое.
- `/vendor/bin/teei_daemon` от `system` с теми же `-r`/`-t` аргументами, что в `microtrust.rc`.
- Проверка: в `dmesg` строка `TEEI BOOT Stage1 Completed`; после перезагрузки первый же снимок `camera-check.sh photo` сохраняется. Одна проверенная постоянная загрузка; отпечаток и keymaster не проверялись.

#### Запуск TEE из boot-образа (проверено 29.11.2026)

- В `ramdisk` лежит копия ограничителя контейнера (heredoc в `scripts/halium`, монтируется поверх `/usr/libexec/pocojban-first-ui`). В неё перед `def prepare():` вставляется [tee-guard.inc](../../device/rosemary/runtime/tee-guard.inc), перед `load_profile()` внутри `prepare` строка `rules = add_tee(rules, sources)`, а перед `state = json.dumps(...)` строка `policy += tee_policy(sources)`. Ядро, DTB и заголовок образа не меняются.
- Раздел `boot_a` здесь 64 МиБ (`0x4000000`), записывается образ целиком; хвост после короткого образа берётся из точного стока (на 34 054 144 байте лежит встроенный `vbmeta` этой версии прошивки). На другом стоке смещения другие.
- Запись: `adb shell sudo reboot bootloader`, проверить `fastboot getvar current-slot` / `unlocked`, `fastboot flash boot_a <образ>`, `fastboot reboot`. Откат: вход в fastboot (громкость вниз + питание) и запись прежнего образа той же командой.
- Грабли: `ueventd` контейнера не создаёт узлы TEE, одного списка разрешённых устройств мало. Образ делает их сам вторым `lxc.hook.mount` (`sh /run/pocojban-tee-nodes.sh`, дописан в подключаемый `devices.conf`; `/run` смонтирован `noexec`, поэтому через `sh`; крючок всегда выходит с 0, чтобы не сорвать запуск контейнера). Перезапускать `teei_daemon` после загрузки TEE нельзя: он зависает в `stopping`, камера не работает.
- **Внимание: образ с этим крючком снят.** После двух удачных загрузок было два самопроизвольных сброса и зависание записи видео; причина не найдена, связь не доказана. Не повторяйте этот шаг как готовое решение. Две удачные загрузки: `TEEI BOOT Stage1 Completed` на 26–28-й секунде, ещё до `tee-bringup.sh`, первый снимок сохраняется. Выигрыша по времени по сравнению с запуском скриптом нет (камера 65–67 с); это основа для переноса следующих служб в `init`. Сборочный скрипт образа зависит от приватной цепочки сборки и не опубликован.

Проверка: [camera-check.sh](../../device/rosemary/runtime/camera-check.sh) `photo` или `video 1280x720 3` (камера выбирается `PJ_CAMERA=N`; файлы удаляются). Длины дорожек: [mp4-tracks.py](../../device/rosemary/runtime/mp4-tracks.py). Не решено: картинка начинается через ~1,2 с после нажатия; синхронность на слух не проверена; широкоугольный объектив не работает.

### Фонарик — [torch-bridge.py](../../device/rosemary/runtime/torch-bridge.py), [torch-bringup.sh](../../device/rosemary/runtime/torch-bringup.sh)

Работают только ioctl `/dev/flashlight` (magic `'S'`): `SET_DRIVER` 30, `SET_TIMEOUT` 100, `SET_DUTY` 110, `SET_ONOFF` 115; аргумент — три `int` (`1, ct, значение`), обязательно для обоих `ct` 1 и 2; уровень фонарика 6. Индикатору Ubuntu подставлен свой `deviceinfo` с путём к FIFO.

### Батарея — [fuelgauged-service.sh](../../device/rosemary/runtime/fuelgauged-service.sh)

Штатный `/vendor/bin/fuelgauged` от uid 1000. Вместо раздела `nvcfg` — `tmpfs` на `/mnt/vendor/nvcfg`; файл состояния `fg/old_fg_data` копируется на диск хоста. Настоящий NV-раздел не монтируется.

### Приложения из магазина — [apps-bringup.sh](../../device/rosemary/runtime/apps-bringup.sh)

Симптом: Компас, GPSTool и Калькулятор не показывают первый кадр. Найдено через `strace` (только `recvmsg`): у ограниченного приложения сообщения с дескрипторами буфера приходят с `MSG_CTRUNC`. Второй дескриптор gralloc — `/dev/ashmem`, которого нет в профиле.

Решение: в копию `/usr/share/apparmor/hardware/graphics.d` добавлен файл со строкой `/dev/ashmem rw,`, копия смонтирована поверх, click-профили перезагружены `apparmor_parser -r --skip-cache`. **Это расширяет песочницу всех приложений** — решайте осознанно.

### Модем (GSM) — [modem-bringup.sh](../../device/rosemary/runtime/modem-bringup.sh)

Запускается из `hardware-boot.sh` при загрузке, можно и вручную (`sudo sh modem-bringup.sh [files|md|ril]`). Модем пишет в `nvdata` и `protect1/2`, где лежит IMEI, поэтому настоящие разделы ему не даются: они защищены от записи (`blockdev --getro` = 1, иначе скрипт отказывается работать), не монтируются, а в контейнере нет блочных устройств. Всё, что модем записал, пропадает при перезагрузке. **Сделайте резервную копию заводских разделов до любых опытов.**

1. Раздел читается `dd` в образ в `/run`, образ монтируется `ro,noload`, файлы переносятся `tar` в `tmpfs` внутри контейнера (`/mnt/vendor/nvdata`, `protect_f`, `protect_s`), образ удаляется.
2. Копиям назначается группа `1000` и `g+rwX`: `lxc-attach` даёт процессу только одну группу, а файлы принадлежат то `system`, то `radio`. Без этого `assert` в `nvram_drval_fat.c`, строка 940.
3. `otp`, `md1img_a`, `para` кладутся обычными файлами в `/dev/block/<имя настоящего устройства, например sdcNN>` со ссылками `/dev/block/by-name/*`: библиотека OTP берёт имя цели ссылки и ищет его в `/sys/block`.
4. Узлы `/dev/ccci*`, `/dev/ttyC*` разрешаются в cgroup контейнера.
5. `setprop ro.miui.build.region global` (на этой прошивке `ro.product.mod_device=rosemary_p_global`): модем спрашивает это MIUI-свойство и без него падает с `assert` в `custom_nvram_sec.c`, строка 1634. Для других регионов значение будет другим.
6. Запуск: `nvram_daemon`, HAL `nvram@1.1`, `ccci_mdinit 0`, `ccci_rpcd 0`; готовность это `md1:4` в `/sys/kernel/ccci/boot`, проверяется повторно через 10 с.
7. Каталог `/dev/radio` (на Android его создаёт init), затем `gsm0710muxd -s /dev/ttyC0 -f 512 -n 8 -m basic` и `mtkfusionrild -l libmtk-ril.so`.
8. `ofono`: Ubuntu Touch по умолчанию берёт старый плагин `ril`. Нужен `ofono-binder-plugin` (с расширением `mtk`): drop-in в `/run/systemd/system/ofono.service.d` и `binder.conf` с `ExpectSlots = slot1,slot2`, наложенный на `/etc/ofono` в пространстве имён PID 1 (`nsenter -t 1 -m`).

Проверено после чистой перезагрузки: два модема в `ofono`, IMEI читается (контрольная сумма сходится), поиск сетей находит операторов, семь заводских разделов не изменились. С живой SIM телефон после перезагрузки сам регистрируется в сети (сначала наблюдался 3G, позже LTE). Исходящие и входящие вызовы проходят; на первых двух звонках после загрузки падал PulseAudio при переключении карты в `voicecall` (причина пока не найдена). Звук разговора сначала молчал, а PulseAudio падал на первых звонках: драйвер MediaTek открывает `Hostless_Speech` с `stop_threshold = -1`, а 64-битная `libtinyalsa` передаёт ядру 4294967295, и `START` возвращает `EPIPE`. Исправление: [patch-tinyalsa.py](../../device/rosemary/runtime/patch-tinyalsa.py) меняет в `pcm_open` одну инструкцию (`ldr w8` на `ldrsw x8`, смещение `0x7a74`, SHA256 исходной `/android/apex/com.android.vndk.v31/lib64/libtinyalsa.so`: `7c02ced6ec2be32061587e78aec019285925c3e288554623b04fdc02478cf730`); копия накладывается из каталога скриптов (`/run` смонтирован с `noexec`). После этого собеседника слышно.

Громкая связь молчала отдельно: в `audio_device.xml` путь `MD1_TO_CAPTURE6` подаёт на ЦАП `DL4` (звук, обработанный на стороне процессора), а эта обработка здесь молчит. [patch-audio-device.py](../../device/rosemary/runtime/patch-audio-device.py) даёт этому пути прямое соединение `ADDA_DL_CHx PCM_2_CAP_CH1`, как у разговорного динамика. Обработки динамика и опорного сигнала эхоподавления при этом нет. Мобильный интернет отдельных действий не потребовал: `ofono` подключается сам, `NetworkManager` поднимает контекст `internet` (интерфейс `ccmni0`); при выключенном Wi-Fi страницы открываются по LTE, после перезагрузки тоже. SMS отправляются и принимаются. **Не проверены** MMS, скорость и раздача.

Приложение «Сообщения» (`lomiri-messaging-app` 2.0.1) падало через секунду после запуска: Qt разыменовывает нулевой указатель, пока `BottomEdge` заранее строит `Messages.qml`. Исправление в [apps-bringup.sh](../../device/rosemary/runtime/apps-bringup.sh): копия `/usr/share/lomiri-messaging-app/MessagingBottomEdge.qml` с `preloadContent: false` накладывается через bind mount.

Сила сигнала: телефон был зарегистрирован, но панель показывала «нет сигнала», а в radio-логе было `getSignalStrengthResponse_1_2: Invalid response`. `libmtk-ril` отдаёт структуру в 108 байт, а `/vendor/lib64/librilfusion.so` передаёт 108 байт только клиентам radio 1.4 и 1.6 (ветка 1.2 ждёт 84). Исправление без патчей: `radioInterface = 1.4` в обоих слотах `binder.conf`. Проценты `ofono-binder-plugin` считает по зашитой таблице (LTE RSRP: −115 дБм это 1%, −85 дБм это 100%), поэтому при слабом приёме шкала почти пустая.

### Загрузка и USB

Порядок запуска в [hardware-boot.sh](../../device/rosemary/runtime/hardware-boot.sh): модем, приложения, вибрация, Bluetooth, GPS, датчики и фонарик поднимаются одновременно сразу после контейнера Android (фонарик после появления сеанса); «звук → видео → камера» идут по очереди: рядом со звуком перезапуск `media-hub` задерживал PulseAudio на 90 с и падали службы камеры. Bluetooth ждёт появления `/dev/stpbt`. TEE стартует вместе с ними; камера ждёт его, пробного снимка больше нет. Замер на трёх перезагрузках: Bluetooth 41–43 с, звук 49–52 с, модем 58–62 с, всё железо 91–97 с с пробным снимком (было 205 с) и ~65 с после замены его на TEE (одна загрузка).

- [kmsg-keep.py](../../device/rosemary/runtime/kmsg-keep.py): пишет журнал ядра на диск по ходу работы (по файлу на загрузку, не больше 8 МБ, шесть загрузок, строка `alive` раз в 10 с). Нужен, потому что `journald` здесь с `ReadKMsg=no`, а `pstore` после аппаратного сброса был пуст. В журнале могут быть идентификаторы: не публиковать.
- [boot-trim.sh](../../device/rosemary/runtime/boot-trim.sh) `apply|undo`: маскирует `biometryd` и `serial-getty@ttyS0`, откладывает Bluetooth и локацию до готовности их HAL.
- [early-adb.sh](../../device/rosemary/runtime/early-adb.sh): ADB примерно на 26-й секунде (нужен помощник из базового слоя).
- [adb-replug.sh](../../device/rosemary/runtime/adb-replug.sh): после переподключения кабеля отцепляет UDC, перезапускает `adbd`, подключает обратно.
- [core-backtrace.py](../../device/rosemary/runtime/core-backtrace.py): стек упавшего потока из core-файла без gdb — так найдена `libmisound`.

## Установка надстройки

Проще всего установщиком: `python tools/install.py check`, затем `install` ([начало работы](GETTING-STARTED.md)). Ниже те же действия вручную.

С компьютера, из корня репозитория (серийный номер выберите сами, если устройств несколько):

```sh
adb push device/rosemary/runtime /tmp/pj-runtime
```

На телефоне от root:

```sh
base=/userdata/system-data
install -d $base/pocojban-hardware $base/pocojban-early-adb $base/pocojban-fuelgauge $base/pocojban-bluetooth/modules
cd /tmp/pj-runtime
install -m 755 *.sh *.py $base/pocojban-hardware/
install -m 644 media-hub-aa-label.conf pocojban-aa-label.service $base/pocojban-hardware/
install -m 755 early-adb.sh adb-replug.sh $base/pocojban-early-adb/
install -m 755 fuelgauged-service.sh $base/pocojban-fuelgauge/
install -m 644 pocojban-hardware.service pocojban-early-adb.service pocojban-adb-replug.service pocojban-fuelgauge.service /etc/systemd/system/
# модули Bluetooth из своей сборки положить в $base/pocojban-bluetooth/modules/
sh $base/pocojban-hardware/boot-trim.sh apply
systemctl daemon-reload
systemctl enable --now pocojban-hardware pocojban-adb-replug pocojban-fuelgauge pocojban-early-adb
touch $base/pocojban-early-adb/armed
```

`pocojban-aa-label.service` — пользовательская служба, её ставит сам `media-bringup.sh`.

Проверка (весь подъём заканчивается примерно на 170-й секунде после включения):

```sh
journalctl -b -u pocojban-hardware -o cat | grep -E "_rc=|ready|failed"
```

Ожидается `bt_rc=0 gps_rc=0 media_rc=0 camera_rc=0 torch_rc=0 vibrator_rc=0 apps_rc=0 autosleep_rc=0` и `sensors_rc=0 audio_rc=0`.

Откат:

```sh
systemctl disable pocojban-hardware pocojban-adb-replug pocojban-fuelgauge pocojban-early-adb
sh /userdata/system-data/pocojban-hardware/boot-trim.sh undo
reboot
```

Перезагрузка снимает все монтирования, права на узлы и правки AppArmor. На диске остаются каталоги `/userdata/system-data/pocojban-*` и настройки пользователя `phablet`: `~/.config/systemd/user/media-hub.service.d/`, `pocojban-aa-label.service`, `~/.config/pocojban-deviceinfo/`, `ayatana-indicator-power.service.d/pocojban-torch.conf`.

Эта последовательность установки записана по расположению файлов на рабочем телефоне; **чистая установка с нуля по ней не проверялась**.
