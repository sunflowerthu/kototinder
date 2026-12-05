import 'package:material_ui/material_ui.dart';

import 'breed_catalog.dart';
import 'cat_api.dart';
import 'load_failure.dart';

void main() => runApp(KototinderApp(api: CatApi()));

class KototinderApp extends StatelessWidget {
  const KototinderApp({super.key, required this.api});

  final CatApi api;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Кототиндер',
    theme: ThemeData(colorSchemeSeed: const Color(0xff9a412b)),
    home: DiscoveryScreen(api: api),
  );
}

class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key, required this.api});

  final CatApi api;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  Cat? _cat;
  MemoryImage? _photo;
  String? _error;
  int _likes = 0;
  bool _loading = false;
  double _drag = 0;
  int _tab = 0;
  bool _catalogOpened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loading && _cat == null && _error == null) _loadCat();
  }

  @override
  void dispose() {
    widget.api.close();
    super.dispose();
  }

  Future<void> _loadCat() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _cat = null;
      _photo = null;
      _drag = 0;
    });

    try {
      final cat = await widget.api.nextCat();
      if (!mounted) return;
      final photo = MemoryImage(cat.photo);
      var imageFailed = false;
      await precacheImage(
        photo,
        context,
        onError: (error, stackTrace) => imageFailed = true,
      );
      if (!mounted) return;
      if (imageFailed) {
        throw const CatApiException('Не удалось открыть фотографию.');
      }
      setState(() {
        _cat = cat;
        _photo = photo;
        _loading = false;
      });
    } on CatApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  void _react({required bool like}) {
    if (_loading || _cat == null) return;
    if (like) setState(() => _likes++);
    _loadCat();
  }

  void _openDetails(Cat cat, MemoryImage photo) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BreedDetails(breed: cat.breed, photo: photo),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = _cat;
    final photo = _photo;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Кототиндер'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Semantics(
              key: const ValueKey('like_counter'),
              identifier: 'like_counter',
              child: Text('Лайки: $_likes'),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() {
          _tab = index;
          if (index == 1) _catalogOpened = true;
        }),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.pets), label: 'Коты'),
          Semantics(
            key: const ValueKey('breeds_tab'),
            identifier: 'breeds_tab',
            child: const NavigationDestination(
              icon: Icon(Icons.list_alt),
              label: 'Породы',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            TickerMode(enabled: _tab == 0, child: _buildDiscovery(cat, photo)),
            if (_catalogOpened)
              TickerMode(
                enabled: _tab == 1,
                child: BreedCatalog(api: widget.api),
              )
            else
              const SizedBox.shrink(),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscovery(Cat? cat, MemoryImage? photo) {
    final ready = cat != null && photo != null;
    return LayoutBuilder(
      builder: (context, viewport) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: ((viewport.maxHeight - 108) * 0.8)
                        .clamp(200.0, 440.0)
                        .toDouble(),
                  ),
                  child: Semantics(
                    key: ready ? const ValueKey('cat_card') : null,
                    identifier: ready ? 'cat_card' : null,
                    child: AspectRatio(
                      aspectRatio: 0.8,
                      child: Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: ready
                            ? GestureDetector(
                                onTap: () => _openDetails(cat, photo),
                                onHorizontalDragUpdate: (event) {
                                  setState(() => _drag += event.delta.dx);
                                },
                                onHorizontalDragCancel: () {
                                  setState(() => _drag = 0);
                                },
                                onHorizontalDragEnd: (event) {
                                  final distance = _drag;
                                  if (distance.abs() >= 55) {
                                    _react(like: distance > 0);
                                  } else {
                                    setState(() => _drag = 0);
                                  }
                                },
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image(image: photo, fit: BoxFit.cover),
                                    Align(
                                      alignment: Alignment.bottomCenter,
                                      child: ColoredBox(
                                        color: const Color(0xe6201410),
                                        child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: SizedBox(
                                            width: double.infinity,
                                            child: Semantics(
                                              key: const ValueKey(
                                                'cat_breed_name',
                                              ),
                                              identifier: 'cat_breed_name',
                                              child: Text(
                                                cat.breed.name,
                                                style: const TextStyle(
                                                  fontSize: 24,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_drag.abs() > 12)
                                      Center(
                                        child: Chip(
                                          label: Text(
                                            _drag > 0 ? 'Лайк' : 'Пропуск',
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              )
                            : _error != null
                            ? LoadFailure(message: _error!, retry: _loadCat)
                            : const Center(child: CircularProgressIndicator()),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    Semantics(
                      key: const ValueKey('dislike_button'),
                      identifier: 'dislike_button',
                      child: OutlinedButton.icon(
                        onPressed: ready ? () => _react(like: false) : null,
                        icon: const Icon(Icons.close),
                        label: const Text('Пропуск'),
                      ),
                    ),
                    Semantics(
                      key: const ValueKey('like_button'),
                      identifier: 'like_button',
                      child: FilledButton.icon(
                        onPressed: ready ? () => _react(like: true) : null,
                        icon: const Icon(Icons.favorite),
                        label: const Text('Лайк'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
