[English](../SOURCES.md) · **Русский**

# Источники, прошивки и инструменты

Эти ссылки помогают изучать и воспроизводить разработку. Ни один перечисленный архив не является готовой прошивкой POCOjban. Перед загрузкой проверяйте источник, условия использования, модель и совместимость.

## Документация и инструменты

| Проект / владелец | Ссылка | Назначение |
|---|---|---|
| UBports | [Руководство портирования](https://docs.ubports.com/en/latest/porting/) | Архитектура Ubuntu Touch и требования к порту |
| Halium | [Документация](https://docs.halium.org/en/latest/) | Совместимость Android HAL и Linux userspace |
| Google / Android | [Platform Tools](https://developer.android.com/tools/releases/platform-tools) | ADB и Fastboot; используемую версию нужно фиксировать для каждого теста |
| OpenStore | [Каталог](https://open-store.io/) | Приложения Ubuntu Touch |
| UBports | [Репозиторий пакетов](https://repo.ubports.com/) | Пакеты, версии и подписанные индексы |
| UBports | [Jenkins](https://ci.ubports.com/) | Сборочные артефакты; старые задания могут исчезать |
| v2rayA | [Официальные выпуски](https://github.com/v2rayA/v2rayA/releases) | Дополнительный VPN/proxy-интерфейс; см. ограничение TUN в [уроках](LESSONS.md) |
| Magisk | [Официальные выпуски](https://github.com/topjohnwu/Magisk/releases) | Применялся при подготовке Android; не требуется для чтения или проверки этого репозитория |

## Источники опубликованных файлов базы

| Источник | Для чего |
|---|---|
| [LineageOS kernel @ 30485853](https://github.com/LineageOS/android_kernel_xiaomi_mt6785/tree/30485853fa89e394dbc3852b1e79c11a8b74f28c) | исходники ядра телефона |
| [Android clang prebuilts](https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/) | компилятор r416183b |
| [UBports: standalone kernel build](https://docs.ubports.com/en/latest/porting/build_and_boot/standalone_kernel_build.html) | откуда фрагмент конфигурации Halium |
| [Ubuntu source: lxc 5.0.3-2ubuntu7.3](https://launchpad.net/ubuntu/+source/lxc/1:5.0.3-2ubuntu7.3) | основа для патча LXC |
| [Halium initramfs-tools](https://github.com/Halium/initramfs-tools-halium) | скрипты ранней загрузки |
| [lomiri-indicator-network](https://gitlab.com/ubports/development/core/lomiri-indicator-network) | исходники индикатора сети |
| [v2rayA 2.5.16](https://github.com/v2rayA/v2rayA/tree/v2.5.16) | основа для патча DNS в TUN |
| [AOSP mkbootimg](https://android.googlesource.com/platform/system/tools/mkbootimg/) | разбор и сборка boot-образов |
| [bluebinder](https://github.com/mer-hybris/bluebinder) | мост Bluetooth к службе Android |
| [LineageOS: proprietary-files.txt](https://github.com/LineageOS/android_device_xiaomi_rosemary/blob/5fb8bf1da13ce4f2501d10ab9a62ffbfe953b2e0/proprietary-files.txt) | перечень закрытых файлов vendor (самих файлов здесь нет) |
| [MiCode: rosemary.dts](https://github.com/MiCode/Xiaomi_Kernel_OpenSource/blob/7094834e4fca19af2ca43a752debf95c0022b949/arch/arm64/boot/dts/mediatek/rosemary.dts) | дерево устройств производителя |
| [Volla: AppArmor backport](https://gitlab.com/ubports/porting/reference-device-ports/android11/volla-phone-22/kernel-volla-mt6768/-/commit/2604892d8149b3d2504ce896bb1f24a6bea0e7d8) | изучали, в ядро телефона **не применяли** |
| [LoneHydra: rosemary images](https://github.com/LoneHydra/ubuntu-touch_rosemary_images) | изучали для сравнения |
| [KYRYLOSALOHUB: Halium-rosemary](https://github.com/KYRYLOSALOHUB/Halium-rosemary) | изучали для сравнения |
| [Ubuntu Touch devices](https://devices.ubuntu-touch.io/) | официальный список устройств |

## Firmware производителя

Исторический пакет глобальной MIUI для варианта `rosemary_p_global`:

[Xiaomi V14.0.17.0.TFFMIXM — fastboot archive](https://cdnorg.d.miui.com/V14.0.17.0.TFFMIXM/rosemary_p_global_images_V14.0.17.0.TFFMIXM_20241217.0000.00_13.0_global_e6f691d94a.tgz).

URL указывает на домен распространения Xiaomi. В текущем публичном выпуске содержимое архива, подпись и контрольная сумма заново не проверены. Ссылка не является рекомендацией прошивать пакет на произвольный `rosemary`. Архив не зеркалируется и не входит в лицензию POCOjban. Скрипт блокировки загрузчика использовать нельзя.

## Компоненты исследованной базы

| Компонент | Закреплённый источник | Исторический SHA-256 |
|---|---|---|
| Ubuntu Touch ARM64 rootfs 24.04-2.2 | [Архив UBports](https://system-image.ubports.com/pool/rootfs-4245994eb1eb8ac18c7db218e757119357358ce2e161e25e58d3c917dc69be62.tar.xz) | `977ff012950e4735733ebbbe7644cd8b636f0d3150fddcd5f76a63c72bd1d6fa` |
| Halium 12 generic ARM64, CI 1346 | [Архив Jenkins](https://ci.ubports.com/job/UBportsCommunityPortsJenkinsCI/job/ubports%252Fporting%252Fcommunity-ports%252Fjenkins-ci%252Fgeneric_arm64/job/halium-12.0/1346/artifact/halium_halium_arm64.tar.xz) | `0b0a951bff4b0dc08ce623e43b64a180c2e2b4cf6dd3d10b4470bc4603d6f2d0` |
| Halium dynparts initramfs ARM64 | [Выпуск Halium](https://github.com/Halium/initramfs-tools-halium/releases/download/dynparts/initrd.img-touch-arm64) | `da1073d025e3ffca88b70463841509260e364771ce0733ed76a0b6eaf7eedc8e` |

Хеши взяты из проверок разработчика, а не вычислены заново при подготовке этой страницы. Для rootfs исторически проверялась цепочка подписей UBports; независимая проверка исходного доверенного сертификата не проводилась. Для Halium GSI и initramfs криптографическая подпись не подтверждена. Эти входы требуют собственной адаптации устройства.

## Исходники для исследования

| Владелец / проект | Ревизия | Ограничение |
|---|---|---|
| MiCode — [Xiaomi Kernel OpenSource](https://github.com/MiCode/Xiaomi_Kernel_OpenSource) | Ветка `rosemary-r-oss`, commit `7094834e4fca19af2ca43a752debf95c0022b949` | Историческое ядро Android R; точное соответствие текущему vendor M5s не подтверждено |
| LineageOS — [device xiaomi rosemary](https://github.com/LineageOS/android_device_xiaomi_rosemary) | `5fb8bf1da13ce4f2501d10ab9a62ffbfe953b2e0` | Android device source; не доказательство работы Ubuntu Touch |
| LineageOS — [kernel xiaomi mt6785](https://github.com/LineageOS/android_kernel_xiaomi_mt6785) | `30485853fa89e394dbc3852b1e79c11a8b74f28c` | Из него собрано ядро тестового телефона ([базовый слой](BASE.md)) |
| UBports — [generic adaptation build tools](https://gitlab.com/ubports/porting/community-ports/halium-generic-adaptation-build-tools) | `262bf2c97906058f0ce5276c354f13a05a6d7400` | Исследованный рецепт; не переносимая сборка POCOjban |
| Halium — [Android manifest](https://github.com/Halium/android/blob/07e1ae2cec9108932f87085f80ae581a6c819f2d/default.xml) | `07e1ae2cec9108932f87085f80ae581a6c819f2d` | Корневой commit не фиксирует плавающие ветки всех компонентов |
| UBports Community Ports — [Redmi Note 10S donor](https://gitlab.com/ubports/porting/community-ports/android11/xiaomi-redmi-note-10s/xiaomi-rosemary) | `35768c544518bfaf7572906cd97b910ad093cff4` | Донор другой модели; общее имя `rosemary` не доказывает совместимость M5s |

Для kernel и отдельных компонентов действуют GPL и собственные заголовки; device sources и инструменты могут иметь Apache-2.0 и другие условия. Лицензии и полный resolved manifest должны проверяться при переносе каждого компонента. Лицензия MIT этого документа не лицензирует сторонний код или proprietary blobs.
