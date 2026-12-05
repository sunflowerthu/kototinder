import 'dart:async';
import 'dart:io';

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
}
