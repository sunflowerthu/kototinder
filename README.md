# Кототиндер

Flutter-приложение для Android. Карточки случайных котов, лайки и пропуски кнопками и свайпами, счётчик, экран деталей и каталог пород. При ошибке загрузку можно повторить.

## Запуск

Flutter 3.50.1. Запустите Android-эмулятор или подключите устройство. Передайте учебный ключ TheCatAPI, заменив `YOUR_KEY` своим значением.

```powershell
flutter pub get
flutter run --dart-define=CAT_API_KEY=YOUR_KEY
```

Для запуска с локальным игнорируемым файлом `config.json` используйте `flutter run --dart-define-from-file=config.json`. Образец есть в `config.example.json`.

Команда автоматических проверок — `flutter test`.

[Спецификация](openspec/changes/kototinder/specs/cat-discovery/spec.md) · [Журнал проверок](docs/quality-gates.md)
