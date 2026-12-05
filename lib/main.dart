import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';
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
    debugShowCheckedModeBanner: false,
    theme: kototinderTheme,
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
            padding: const EdgeInsets.only(right: 12),
            child: Semantics(
              key: const ValueKey('like_counter'),
              identifier: 'like_counter',
              child: Chip(
                avatar: const Icon(Icons.favorite_outline, size: 16),
                label: Text('Лайки: $_likes'),
              ),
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
    final error = _error;
    final colors = Theme.of(context).colorScheme;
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
                        elevation: 0,
                        color: colors.surfaceContainerHigh,
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ready
                            ? _buildPortrait(cat, photo)
                            : error != null
                            ? LoadFailure(message: error, retry: _loadCat)
                            : const Center(
                                child: CircularProgressIndicator(
                                  semanticsLabel: 'Загрузка кота',
                                ),
                              ),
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
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.secondary,
                        ),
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

  Widget _buildPortrait(Cat cat, MemoryImage photo) {
    final colors = Theme.of(context).colorScheme;
    final likes = _drag > 0;
    return GestureDetector(
      onTap: () => _openDetails(cat, photo),
      onHorizontalDragUpdate: (event) {
        setState(() => _drag += event.delta.dx);
      },
      onHorizontalDragCancel: () => setState(() => _drag = 0),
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
          AnimatedSlide(
            offset: Offset((_drag / 800).clamp(-0.08, 0.08), 0),
            duration: const Duration(milliseconds: 100),
            child: Image(image: photo, fit: BoxFit.cover),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x001b2821), Color(0xf21b2821)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 38, 18, 18),
                child: SizedBox(
                  width: double.infinity,
                  child: Semantics(
                    key: const ValueKey('cat_breed_name'),
                    identifier: 'cat_breed_name',
                    child: Text(
                      cat.breed.name,
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 28,
                        height: 1.15,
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
            Align(
              alignment: const Alignment(0, -0.55),
              child: Chip(
                backgroundColor: likes
                    ? colors.primaryContainer
                    : colors.secondaryContainer,
                avatar: Icon(likes ? Icons.favorite : Icons.close),
                label: Text(likes ? 'Лайк' : 'Пропуск'),
              ),
            ),
        ],
      ),
    );
  }
}
