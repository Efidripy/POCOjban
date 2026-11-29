<p align="right"><a href="README.md">English</a> · <b>Русский</b></p>

<h1 align="center">POCOjban</h1>
<p align="center"><b>Ubuntu Touch на POCO M5s</b><br>экспериментальный неофициальный порт для <code>rosemary</code> (<code>2207117BPG</code>)</p>

<p align="center">
<img src="docs/images/phone-screens.webp" alt="POCO M5s с Ubuntu Touch: заставка загрузки, экран блокировки и рабочий стол" width="100%">
</p>

<p align="center">
<img src="https://img.shields.io/badge/Ubuntu%20Touch-24.04-E95420?logo=ubuntu&logoColor=white" alt="Ubuntu Touch 24.04">
<img src="https://img.shields.io/badge/Halium-12-5e2750" alt="Halium 12">
<img src="https://img.shields.io/badge/kernel-4.19-333333?logo=linux&logoColor=white" alt="Kernel 4.19">
<img src="https://img.shields.io/badge/status-experimental-orange" alt="Experimental">
<a href="https://github.com/Efidripy/POCOjban/actions/workflows/publication.yml"><img src="https://github.com/Efidripy/POCOjban/actions/workflows/publication.yml/badge.svg" alt="Publication check"></a>
<a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="MIT license"></a>
</p>

> [!WARNING]
> Это лабораторный порт, а не телефон на каждый день. Эксперименты могут оставить аппарат без загрузки или без связи. Берите только тот, который не жалко и который вы умеете восстановить.

## Зачем

Дать POCO M5s вторую жизнь с обычным Linux: рабочий стол Lomiri, профиль на внутреннем накопителе и по возможности всё оборудование. Закрытые драйверы Xiaomi и MediaTek остаются Android-службами внутри контейнера, а Ubuntu Touch обращается к ним через Halium.

## Что работает

Наблюдалось на одном тестовом телефоне к 29 ноября 2026 года. Это подтверждение отдельных функций, а не готовность телефона.

| | Функция | Примечания |
|:-:|---|---|
| ✅ | Загрузка до Lomiri | всё оборудование готово примерно через 65 с после включения |
| ✅ | Экран, касания, автоповорот |  |
| ✅ | Звонки, SMS, мобильный интернет (LTE) | работают после каждой перезагрузки |
| ✅ | Динамики и микрофон | звонки работают и через разговорный динамик, и по громкой связи |
| ✅ | Фото, видео со звуком, фонарик | основная и фронтальная камеры |
| ✅ | Wi-Fi, USB ADB | проверен HTTPS по IPv4 |
| ✅ | Bluetooth | сопряжение, звук в наушники |
| ✅ | GPS | позиция под открытым небом |
| ✅ | Датчик света, гироскоп, вибрация, сон и пробуждение | точность компаса не подтверждена |
| ⚠️ | Стабильность | были самопроизвольные перезагрузки, не все объяснены |
| ❌ | Датчик приближения, широкоугольный объектив |  |
| ❔ | Отпечаток, MMS, быстрая зарядка, гарнитура, расход батареи | не работает или не проверено |

Подробности: [матрица состояния](docs/ru/STATUS.md).

## Как это устроено

```mermaid
flowchart TB
    A["Приложения и рабочий стол Lomiri"] --> U["Ubuntu Touch 24.04"]
    U -->|"libhybris / binder"| C["Службы производителя Android 12<br>в контейнере LXC"]
    U --> K["Ядро Linux 4.19"]
    C --> K
    K --> H["Оборудование POCO M5s (MediaTek)"]
    S["Надстройка POCOjban: скрипты и службы systemd"] -.-> U
    S -.-> C
```

## Быстрый старт

> [!IMPORTANT]
> Установщик добавляет слой оборудования на телефон, где **уже есть такая же база** (boot-образ, rootfs, контейнер Android). Ubuntu Touch он не ставит, готовой прошивки здесь нет.

```sh
python tools/install.py check      # только читает
python tools/install.py install    # спросит перед изменениями
adb shell sudo reboot
```

Разделы он не прошивает и не форматирует. Требования, удаление и ограничения: [начало работы](docs/ru/GETTING-STARTED.md).

## Документация

| Документ | Для чего читать |
|---|---|
| [Начало работы](docs/ru/GETTING-STARTED.md) | Что можно сделать с репозиторием сейчас |
| [Состояние](docs/ru/STATUS.md) | Рабочие функции, начатые работы, ограничения |
| [Как это сделано](docs/ru/HOWTO-HARDWARE.md) | Команды, точное оборудование, смещения, установка и откат |
| [Об оборудовании](docs/ru/HARDWARE.md) | Что мешало, что сделано и какой ценой |
| [Архитектура](docs/ru/ARCHITECTURE.md) | Ядро, Android HAL, Ubuntu Touch и хранение данных |
| [План](docs/ru/ROADMAP.md) | Приоритеты и критерии завершения |
| [Уроки](docs/ru/LESSONS.md) | Ошибки, которые нельзя повторять |
| [Базовый слой](docs/ru/BASE.md) | Исходники и конфигурация ядра, патчи контейнера, чего ещё нет |
| [Источники](docs/ru/SOURCES.md) | Прошивки производителя, Ubuntu Touch, Halium и инструменты |
| [Передача проекта](docs/ru/HANDOFF.md) | Контекст и следующие шаги |
| [Участие](docs/ru/CONTRIBUTING.md) | Как помочь и что нельзя публиковать |
| [Политика публикации](docs/ru/PUBLICATION.md) | Что входит в репозиторий и как это проверяется |

## На чём и с чем это сделано

<p align="center">
<img src="https://img.shields.io/badge/Xiaomi-FF6900?style=for-the-badge&logo=xiaomi&logoColor=white" alt="Xiaomi">
<img src="https://img.shields.io/badge/MediaTek-EC9430?style=for-the-badge&logo=mediatek&logoColor=white" alt="MediaTek">
<img src="https://img.shields.io/badge/Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white" alt="Ubuntu">
<img src="https://img.shields.io/badge/Android-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android">
<img src="https://img.shields.io/badge/Linux-333333?style=for-the-badge&logo=linux&logoColor=white" alt="Linux">
<img src="https://img.shields.io/badge/LXC-2C2C2C?style=for-the-badge&logo=linuxcontainers&logoColor=white" alt="LXC">
<img src="https://img.shields.io/badge/Qt-41CD52?style=for-the-badge&logo=qt&logoColor=white" alt="Qt">
<img src="https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white" alt="Python">
<img src="https://img.shields.io/badge/Shell-4EAA25?style=for-the-badge&logo=gnubash&logoColor=white" alt="Shell">
<img src="https://img.shields.io/badge/Bluetooth-0082FC?style=for-the-badge&logo=bluetooth&logoColor=white" alt="Bluetooth">
<img src="https://img.shields.io/badge/Git-F05032?style=for-the-badge&logo=git&logoColor=white" alt="Git">
<img src="https://img.shields.io/badge/GitHub_Actions-2088FF?style=for-the-badge&logo=githubactions&logoColor=white" alt="GitHub Actions">
</p>

<sub>Названия и логотипы принадлежат их владельцам и показывают только, на чём работает проект и что в нём использовано. Проект не связан с Xiaomi, Canonical, UBports, Google, MediaTek и другими из них и не одобрен ими. Ubuntu Touch развивает [UBports](https://ubports.com/), слой совместимости — [Halium](https://halium.org/).</sub>

## Чего здесь нет

Нет готовой прошивки, установщика базового слоя и полной воспроизводимой сборки: опубликована только [часть базового слоя](docs/ru/BASE.md). Частные журналы тестов, резервные копии, идентификаторы устройства и закрытые компоненты Xiaomi и MediaTek не публикуются.

## Лицензия

Оригинальные материалы проекта распространяются по [MIT](LICENSE). Ссылки на стороннее ПО не меняют его лицензии и не разрешают распространять закрытые компоненты производителей.
