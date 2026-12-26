<p align="center">
  <img src="./assets/logo.png" width="96" alt="Логотип Romath">
</p>

<h1 align="center">Romath</h1>

<p align="center">VPN-клиент для Android и Windows на ядре Xray.</p>

<p align="center"><a href="#english">English</a></p>

> [!IMPORTANT]
> Romath - только приложение. Он не даёт серверы, не продаёт подписки и не принимает оплату. По вопросам оплаты и работы серверов обращайтесь к своему VPN-сервису.

## Что умеет

- Ссылки на серверы, QR-коды и подписки.
- Серверы сгруппированы по подпискам, задержка измеряется в миллисекундах.
- Маршрутизация по ссылкам Happ и INCY, блокировка рекламы.
- Два стиля: точечный Matrix и Material You с выбором цвета.
- Виджет и плитка быстрых настроек на Android.

## Загрузка

APK для Android (arm64) лежит в разделе [Releases](https://github.com/demchishin360-stack/romath/releases). О новых версиях Romath сообщит сам. Сборки для Windows пока нет.

## Сборка

[Подготовка к разработке](./readme/FIRST_RUN.ru.md) · [Руководство по сборке](./build_scripts/README.md)

Для сборки рядом с этой папкой нужна библиотека [libXray](https://github.com/XTLS/libXray).

## Основа и лицензия

Romath - изменённая версия [OneXray](https://github.com/YuanDevTeam/OneXray) 26.12.5 от Yuan Dev Team. Изменения вносятся с 25 декабря 2026 года, все они видны в истории коммитов. Romath не связан с авторами OneXray: об ошибках в Romath пишите [сюда](https://github.com/demchishin360-stack/romath/issues), а не им.

Код распространяется по лицензии [GPL-3.0](./LICENSE). [Дополнительное разрешение](./LICENSE-EXCEPTION) авторов OneXray относится только к их коду.

В подробной документации и сценариях сборки местами осталось имя OneXray.

---

## English

Romath is a VPN client for Android and Windows built on Xray-core. It is a client only: it provides no servers and sells no subscriptions.

It is a modified version of [OneXray](https://github.com/YuanDevTeam/OneXray) 26.12.5 by Yuan Dev Team, changed since 25 December 2026; the commit history lists every change. Romath is not affiliated with the OneXray authors. Please report Romath problems [here](https://github.com/demchishin360-stack/romath/issues), not to them.

An Android APK (arm64) is available under [Releases](https://github.com/demchishin360-stack/romath/releases). To build Romath yourself, see [development setup](./readme/FIRST_RUN.md) and the [build guide](./build_scripts/README.md).

Licensed under [GPL-3.0](./LICENSE). The [additional permission](./LICENSE-EXCEPTION) from the OneXray authors covers their code only.
