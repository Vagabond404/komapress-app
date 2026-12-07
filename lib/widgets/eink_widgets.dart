import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/kavita_models.dart';
import '../theme/eink_theme.dart';

class EinkCoverImage extends StatelessWidget {
  final String url;
  final BoxFit fit;

  const EinkCoverImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
  });

  // Gentle matte paper print filter (subtle, never overly yellow)
  static const ColorFilter _subtlePrintFilter = ColorFilter.matrix(<double>[
    0.88, 0.08, 0.04, 0, 2,
    0.06, 0.89, 0.05, 0, 1,
    0.05, 0.07, 0.85, 0, -1,
    0,    0,    0,    1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    return ColorFiltered(
      colorFilter: _subtlePrintFilter,
      child: CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        placeholder: (context, _) => Container(
          color: p.paperDim,
          child: Center(
            child: Icon(Icons.menu_book_outlined, color: p.inkMuted, size: 28),
          ),
        ),
        errorWidget: (context, _, __) => Container(
          color: p.paperDim,
          child: Center(
            child: Icon(Icons.broken_image_outlined, color: p.inkMuted, size: 26),
          ),
        ),
      ),
    );
  }
}

class EinkSectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;

  const EinkSectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.onTrailingTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              if (trailing != null)
                GestureDetector(
                  onTap: onTrailingTap,
                  child: Text(
                    trailing!,
                    style: TextStyle(
                      color: p.inkSoft,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Container(height: 1.5, color: p.ink),
        ],
      ),
    );
  }
}

class EinkSeriesCard extends StatelessWidget {
  final KavitaSeries series;
  final String coverUrl;
  final VoidCallback onTap;

  const EinkSeriesCard({
    super.key,
    required this.series,
    required this.coverUrl,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = EinkPalette.of(context);
    final pct = (series.progress * 100).round();
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: p.paperBright,
          border: Border.all(color: p.ink, width: 1),
          borderRadius: BorderRadius.circular(2),
          boxShadow: [
            BoxShadow(
              color: p.paperDeep,
              offset: const Offset(2, 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  EinkCoverImage(url: coverUrl),
                  if (series.pagesRead == 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                        color: p.ink,
                        child: Text(
                          'NOUVEAU',
                          style: TextStyle(
                            color: p.paperBright,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              height: 3,
              color: p.paperDeep,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: series.progress,
                child: Container(color: p.ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    series.displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    series.pagesRead > 0 ? '$pct% · ${series.pages} p.' : '${series.pages} pages',
                    style: TextStyle(
                      color: p.inkMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
