import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:kototinder/cat_api.dart';
import 'package:kototinder/main.dart';

class ControlledCatApi extends CatApi {
  ControlledCatApi()
    : super(
        client: MockClient(
          (_) async => throw StateError("Unexpected HTTP request"),
        ),
      );

  final requests = <Completer<Cat>>[];
  final catalogRequests = <Completer<List<Breed>>>[];

  @override
  Future<List<Breed>> fetchBreeds() {
    final request = Completer<List<Breed>>();
    catalogRequests.add(request);
    return request.future;
  }

  @override
  Future<Cat> nextCat() {
    final request = Completer<Cat>();
    requests.add(request);
    return request.future;
  }
}

void main() {
  testWidgets('buttons, swipes and Back share the same current cat state', (
    tester,
  ) async {
    final api = ControlledCatApi();
    final bytes = File('android/app/src/main/res/mipmap-mdpi/ic_launcher.png')
        .readAsBytesSync();
    await tester.pumpWidget(KototinderApp(api: api));

    Future<void> showCat(String name) async {
      final imageReady = find.text(name);
      await tester.runAsync(() async {
        api.requests.last.complete(
          Cat(
            breed: Breed.fromJson({
              'name': name,
              'description': 'Описание $name',
            }),
            photo: bytes,
          ),
        );
        for (
          var attempt = 0;
          attempt < 100 && imageReady.evaluate().isEmpty;
          attempt++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      expect(imageReady, findsOneWidget);
    }

    await showCat('Первая порода');
    final initialPhoto = tester.widget<Image>(find.byType(Image)).image;
    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();
    expect(find.text('Описание Первая порода'), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).image, initialPhoto);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Первая порода'), findsOneWidget);
    expect(find.text('Лайки: 0'), findsOneWidget);
    expect(api.requests, hasLength(1));

    final like = find.widgetWithText(FilledButton, 'Лайк');
    await tester.tap(like);
    await tester.tap(like);
    await tester.pump();
    expect(find.text('Лайки: 1'), findsOneWidget);
    expect(api.requests, hasLength(2));

    await showCat('Вторая порода');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Пропуск'));
    await tester.pump();
    expect(find.text('Лайки: 1'), findsOneWidget);
    expect(api.requests, hasLength(3));

    await showCat('Третья порода');
    await tester.drag(find.byType(Image), const Offset(140, 0));
    await tester.pump();
    expect(find.text('Лайки: 2'), findsOneWidget);
    expect(api.requests, hasLength(4));

    await showCat('Четвёртая порода');
    await tester.drag(find.byType(Image), const Offset(-140, 0));
    await tester.pump();
    expect(find.text('Лайки: 2'), findsOneWidget);
    expect(api.requests, hasLength(5));
  });

  testWidgets('catalog persists across failures and retries on discovery', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      final api = ControlledCatApi();
      final bytes = File('android/app/src/main/res/mipmap-mdpi/ic_launcher.png')
          .readAsBytesSync();
      final breed = Breed.fromJson({
        'name': 'Сибирская',
        'description': 'Описание сибирской породы',
        'origin': 'Россия',
        'temperament': 'Игривый',
        'life_span': '12 – 15',
        'weight': {'metric': '4 – 7'},
        'energy_level': 4,
      });
      Finder mark(String id) => find.byKey(ValueKey(id));
      void checkSemantics(String id) {
        expect(tester.getSemantics(mark(id)).getSemanticsData().identifier, id);
      }

      Future<void> waitFor(Finder finder, VoidCallback complete) async {
        await tester.runAsync(() async {
          complete();
          for (
            var attempt = 0;
            attempt < 150 && finder.evaluate().isEmpty;
            attempt++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        });
        expect(finder, findsOneWidget);
      }

      await tester.pumpWidget(KototinderApp(api: api));
      expect(api.catalogRequests, isEmpty);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      api.requests.single.completeError(const CatApiException('Нет сети'));
      await tester.pumpAndSettle();
      expect(find.text('Нет сети'), findsOneWidget);
      checkSemantics('retry_button');

      await tester.tap(mark('retry_button'));
      await tester.pump();
      await waitFor(mark('cat_card'), () {
        api.requests.last.complete(Cat(breed: breed, photo: bytes));
      });
      for (final id in [
        'cat_card',
        'cat_breed_name',
        'like_button',
        'dislike_button',
        'like_counter',
        'breeds_tab',
      ]) {
        checkSemantics(id);
      }

      await tester.tap(mark('breeds_tab'));
      await tester.pump();
      expect(api.catalogRequests, hasLength(1));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('Коты'));
      await tester.pumpAndSettle();
      expect(mark('cat_card'), findsOneWidget);
      api.catalogRequests.single.complete([breed]);
      await tester.pump();
      await tester.tap(mark('breeds_tab'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(breed.name));
      await tester.pumpAndSettle();
      expect(find.text(breed.description!), findsOneWidget);
      expect(find.byType(ListTile), findsNWidgets(4));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Коты'));
      await tester.pumpAndSettle();

      await tester.tap(mark('like_button'));
      await tester.pump();
      api.requests.last.completeError(
        const CatApiException('Сервис долго не отвечает'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Лайки: 1'), findsOneWidget);
      expect(find.text('Сервис долго не отвечает'), findsOneWidget);
      await tester.tap(mark('retry_button'));
      await tester.pump();
      await waitFor(mark('retry_button'), () {
        api.requests.last.complete(
          Cat(breed: breed, photo: Uint8List.fromList([0, 1, 2])),
        );
      });
      expect(find.text('Не удалось открыть фотографию.'), findsOneWidget);
      expect(mark('cat_card'), findsNothing);
      final like = tester.widget<FilledButton>(
        find.descendant(
          of: mark('like_button'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(like.onPressed, isNull);

      await tester.tap(mark('retry_button'));
      await tester.pump();
      await waitFor(mark('cat_card'), () {
        api.requests.last.complete(Cat(breed: breed, photo: bytes));
      });
      expect(find.text('Лайки: 1'), findsOneWidget);
      await tester.tap(mark('breeds_tab'));
      await tester.pumpAndSettle();
      expect(find.text(breed.name), findsOneWidget);
      expect(api.catalogRequests, hasLength(1));
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('disposing the screen during requests is safe', (tester) async {
    final api = ControlledCatApi();
    await tester.pumpWidget(KototinderApp(api: api));
    await tester.tap(find.byKey(const ValueKey('breeds_tab')));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    api.requests.single.completeError(const CatApiException('Нет сети'));
    api.catalogRequests.single.complete([]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
