# Кототиндер

Flutter-приложение для Android. На первом этапе доступны карточка случайного кота, лайк и пропуск кнопками и свайпами, счётчик и экран деталей.

## Запуск первого этапа

Flutter 3.50.1. Запустите Android-эмулятор или подключите устройство. Передайте учебный ключ TheCatAPI, заменив `YOUR_KEY` своим значением.

```powershell
flutter pub get
flutter run --dart-define=CAT_API_KEY=YOUR_KEY
```

Команда проверки главного сценария с тестовыми данными — `flutter test`.

[Спецификация](openspec/changes/kototinder/specs/cat-discovery/spec.md) · [Журнал проверок](docs/quality-gates.md)
