[English](../BASE.md) · **Русский**

# Базовый слой: ядро и контейнер

Что стоит на телефоне под надстройкой оборудования — в той части, которая опубликована. Сверено с тестовым телефоном 29 ноября 2026 года.

> [!WARNING]
> Это неполный рецепт. Из одних этих файлов загружаемый POCOjban не собрать.

## Ядро

На телефоне ядро LineageOS без изменений: дерево сборки отличается от этого коммита только одной пустой строкой в `fs/pstore/ram.c`. Конфигурация сборки байт в байт совпадает с `/proc/config.gz` телефона. Bluetooth в ней выключен и подключается [модулями](HOWTO-HARDWARE.md).

- Исходники: [LineageOS android_kernel_xiaomi_mt6785 @ 30485853](https://github.com/LineageOS/android_kernel_xiaomi_mt6785/tree/30485853fa89e394dbc3852b1e79c11a8b74f28c) (4.19.325-cip136-st20).
- Полная конфигурация с телефона: [rosemary-4.19.325.config](../../kernel/rosemary-4.19.325.config).
- Фрагменты, из которых она собиралась: [halium](../../kernel/fragments/halium.config), [first-ui](../../kernel/fragments/first-ui.config), [build-ui](../../kernel/fragments/build-ui.config), [ui-security](../../kernel/fragments/ui-security.config).
- Компилятор: [Android clang prebuilts](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/), r416183b.

```sh
# in the kernel tree; clang r416183b from the Android prebuilts on PATH
mkdir -p out
cp /path/to/rosemary-4.19.325.config out/.config
mk() { make O=out ARCH=arm64 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy \
    CLANG_TRIPLE=aarch64-linux-gnu- CROSS_COMPILE=aarch64-linux-gnu- "$@"; }
mk olddefconfig
mk -j"$(nproc)" Image.gz
```

Команды повторяют наш скрипт сборки модулей. Чистая пересборка по этой странице не повторялась, а упаковка результата в boot-образ не опубликована.

## Патчи

| Файл | Что делает | На тестовом телефоне |
|---|---|---|
| [0200-lxc-apparmor-integer-enabled.patch](../../base/lxc/0200-lxc-apparmor-integer-enabled.patch) | LXC 5.0.3 (Ubuntu `5.0.3-2ubuntu7.3`): считать ответ старого ядра `1` как «AppArmor включён»; без этого контейнер не ограничивается | установлен, хеш файла совпадает с нашей сборкой |
| [0001-restrict-mount-helper.patch](../../base/patches/0001-restrict-mount-helper.patch) | `lxc-android-config`: монтировать только vendor и только на чтение; разделы не угадывать | есть |
| [0002-restrict-initrd-mounts.patch](../../base/patches/0002-restrict-initrd-mounts.patch) | initramfs Halium: то же ограничение на раннем этапе | часть boot ramdisk, повторно не проверялось |
| [0003-confine-android-launch.patch](../../base/patches/0003-confine-android-launch.patch) | Контейнер Android: профиль AppArmor, sysfs только на чтение, управляемый запуск init | есть; рабочая конфигурация контейнера позже менялась ещё |
| [lomiri-indicator-network-wlan-fallback.patch](../../base/patches/lomiri-indicator-network-wlan-fallback.patch) | `lomiri-indicator-network` (коммит 4d0ef3): Wi-Fi через NetworkManager, когда у URfkill нет радиомодуля WLAN | работает |
| [v2raya-2.5.16-tun-dns.patch](../../base/patches/v2raya-2.5.16-tun-dns.patch) | v2rayA 2.5.16: DNS через policy routing в режиме TUN | сейчас не установлен; дефект ядра с двухстековым TUN не исправляет |

## Файлы настроек

- [fstab.rosemary](../../base/config/fstab.rosemary): монтирует vendor на чтение
- [lxc-first-ui.conf](../../base/config/lxc-first-ui.conf): ограничения контейнера
- [lxc-pocojban-first-ui.apparmor](../../base/config/lxc-pocojban-first-ui.apparmor): профиль AppArmor, закрывающий блочные устройства
- [10-first-ui.conf](../../base/config/10-first-ui.conf): дополнение systemd для контейнера
- [mount-android-partitions-first-ui.conf](../../base/config/mount-android-partitions-first-ui.conf): порядок монтирования
- [mount-android-vendor-first.service](../../base/config/mount-android-vendor-first.service): служба, монтирующая vendor первой

## Чего ещё нет

Программы `pocojban-first-ui` и её проверочного крючка, помощника монтирования vendor, сборщиков boot-образа, шагов установки rootfs и userdata и инструментов резервного копирования. Закрытые файлы Xiaomi и MediaTek не публикуются никогда.

## Лицензии

Каждый патч и файл ядра идёт под лицензией проекта, который он меняет (Linux: GPL-2.0; LXC: LGPL-2.1+; индикатор: GPL-3.0; v2rayA: AGPL-3.0), а не под MIT этого репозитория. Тексты: [GPL-2.0](../../LICENSES/GPL-2.0.txt), [GPL-3.0](../../LICENSES/GPL-3.0.txt).
