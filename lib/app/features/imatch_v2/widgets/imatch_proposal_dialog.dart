import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import 'package:immoplus/app/design_system/design_system.dart';
import 'package:immoplus/app/features/imatch_v2/data/imatch_v2_models.dart';
import 'package:intl/intl.dart';

/// Dialog "Voir pour demain" (propositions J+1 à J+7) fidèle à la maquette Figma.
/// Supporte les boutons ("Non, passer" / "Voir ces logements") ET le swipe
/// horizontal (gauche = NO, droite = YES) comme spécifié dans le parcours V2.
class ImatchProposalDialog extends StatefulWidget {
  final ImatchProposalModel proposal;
  final VoidCallback onReject;
  final VoidCallback onAccept;
  final bool isLoading;

  const ImatchProposalDialog({
    super.key,
    required this.proposal,
    required this.onReject,
    required this.onAccept,
    this.isLoading = false,
  });

  static Future<bool?> show(
    BuildContext context, {
    required ImatchProposalModel proposal,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: ImatchProposalDialog(
          proposal: proposal,
          onReject: () => Navigator.of(ctx).pop(false),
          onAccept: () => Navigator.of(ctx).pop(true),
        ),
      ),
    );
  }

  @override
  State<ImatchProposalDialog> createState() => _ImatchProposalDialogState();
}

class _ImatchProposalDialogState extends State<ImatchProposalDialog> {
  double _dragX = 0;

  String _subtitle() {
    final p = widget.proposal;
    if (p.checkIn != null && p.checkOut != null) {
      final dm = DateFormat('d MMM', 'fr_FR');
      return 'Du ${dm.format(p.checkIn!)} au ${dm.format(p.checkOut!)}, même commune,\nmême budget';
    }
    return 'Même commune, même budget';
  }

  String _title() {
    final raw = widget.proposal.label.trim();
    if (raw.contains(':')) {
      return raw.split(':').first.trim();
    }
    return raw.isNotEmpty ? raw : 'Voir pour demain';
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.proposal.availableCount;
    return GestureDetector(
      onHorizontalDragUpdate: (d) {
        if (widget.isLoading) return;
        setState(() => _dragX += d.delta.dx);
      },
      onHorizontalDragEnd: (d) {
        if (widget.isLoading) return;
        if (_dragX > 90 || d.velocity.pixelsPerSecond.dx > 500) {
          widget.onAccept();
        } else if (_dragX < -90 || d.velocity.pixelsPerSecond.dx < -500) {
          widget.onReject();
        } else {
          setState(() => _dragX = 0);
        }
      },
      child: Transform.translate(
        offset: Offset(_dragX, 0),
        child: Transform.rotate(
          angle: _dragX * 0.0006,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Container(
              color: AppColors.white,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // En-tête vague rose + icône calendrier
                  SizedBox(
                    height: 118,
                    width: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Positioned.fill(
                          child: CustomPaint(painter: _PinkWavePainter()),
                        ),
                        Positioned(
                          top: 34,
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFE4F0),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Iconsax.calendar,
                              size: 24,
                              color: Color(0xFFE91E79),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 2, 24, 26),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _title(),
                          textAlign: TextAlign.center,
                          style: AppTypography.font(
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _subtitle(),
                          textAlign: TextAlign.center,
                          style: AppTypography.font(
                            fontSize: 13.5,
                            height: 1.4,
                            color: const Color(0xFF8C92A0),
                          ),
                        ),
                        const SizedBox(height: 22),
                        if (count > 0)
                          Text(
                            '$count résidence${count > 1 ? 's' : ''} à découvrir',
                            style: AppTypography.font(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.immoBrandPrimary,
                            ),
                          ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TextButton(
                              onPressed:
                                  widget.isLoading ? null : widget.onReject,
                              child: Text(
                                'Non, passer',
                                style: AppTypography.font(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF7B8190),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton(
                              onPressed:
                                  widget.isLoading ? null : widget.onAccept,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.immoBrandPrimary,
                                foregroundColor: AppColors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              child: widget.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AppColors.white,
                                      ),
                                    )
                                  : Text(
                                      'Voir ces logements',
                                      style: AppTypography.font(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.white,
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dialog affiché en fin de vague lorsqu'il reste encore du stock confirmé
/// (`POST /v2/reverse-searches/sessions/:id/waves` avec `source: CONTINUE`).
class ImatchNextDeckDialog extends StatelessWidget {
  final int remainingCount;
  final VoidCallback onContinue;
  final VoidCallback onEditCriteria;

  const ImatchNextDeckDialog({
    super.key,
    required this.remainingCount,
    required this.onContinue,
    required this.onEditCriteria,
  });

  static Future<bool?> show(
    BuildContext context, {
    required int remainingCount,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: ImatchNextDeckDialog(
          remainingCount: remainingCount,
          onContinue: () => Navigator.of(ctx).pop(true),
          onEditCriteria: () => Navigator.of(ctx).pop(false),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        color: AppColors.white,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 112,
              width: double.infinity,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _PinkWavePainter()),
                  ),
                  Positioned(
                    top: 32,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFE4F0),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Iconsax.layer,
                        size: 24,
                        color: Color(0xFFE91E79),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 2, 24, 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Deck suivant prêt',
                    textAlign: TextAlign.center,
                    style: AppTypography.font(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Vous avez parcouru ce lot. Il reste encore des logements disponibles pour vos dates.',
                    textAlign: TextAlign.center,
                    style: AppTypography.font(
                      fontSize: 13.5,
                      height: 1.4,
                      color: const Color(0xFF8C92A0),
                    ),
                  ),
                  if (remainingCount > 0) ...[
                    const SizedBox(height: 18),
                    Text(
                      '$remainingCount résidence${remainingCount > 1 ? 's' : ''} restante${remainingCount > 1 ? 's' : ''}',
                      style: AppTypography.font(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.immoBrandPrimary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: onEditCriteria,
                        child: Text(
                          'Modifier',
                          style: AppTypography.font(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF7B8190),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: onContinue,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.immoBrandPrimary,
                          foregroundColor: AppColors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        child: Text(
                          'Voir le deck suivant',
                          style: AppTypography.font(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.white,
                          ),
                        ),
                      ),
                    ],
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

class _PinkWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFFFEBF3)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..lineTo(0, size.height * 0.88)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.72,
        size.width * 0.52,
        size.height * 0.44,
      )
      ..quadraticBezierTo(
        size.width * 0.76,
        size.height * 0.22,
        size.width,
        size.height * 0.85,
      )
      ..lineTo(size.width, 0)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
