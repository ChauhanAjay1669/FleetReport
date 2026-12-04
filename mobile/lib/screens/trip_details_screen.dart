import 'dart:io';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/report_formatter.dart';
import '../core/utils/trip_pdf_generator.dart';
import '../models/trip.dart';
import '../providers/trip_provider.dart';
import '../widgets/info_row.dart';
import '../widgets/status_badge.dart';
import '../widgets/trip_report_card.dart';

enum _ShareMode { imageCard, text, pdf }

class TripDetailsScreen extends ConsumerStatefulWidget {
  const TripDetailsScreen({
    super.key,
    required this.tripId,
    this.initialTrip,
  });

  final String tripId;
  final Trip? initialTrip;

  @override
  ConsumerState<TripDetailsScreen> createState() => _TripDetailsScreenState();
}

class _TripDetailsScreenState extends ConsumerState<TripDetailsScreen> {
  final GlobalKey _cardBoundaryKey = GlobalKey();
  Trip? _trip;
  bool _isLoading = false;
  bool _isSharing = false;

  @override
  void initState() {
    super.initState();
    _trip = widget.initialTrip;
    if (_trip == null) {
      _loadTrip();
    }
  }

  Future<void> _loadTrip() async {
    setState(() => _isLoading = true);
    final fetched =
        await ref.read(tripProvider.notifier).fetchTripById(widget.tripId);
    if (mounted) {
      setState(() {
        _trip = fetched;
        _isLoading = false;
      });
    }
  }

  Future<List<XFile>> _downloadExtraPhotos(Trip trip,
      {int maxFiles = 9}) async {
    final files = <XFile>[];
    final urls = <String>[
      if (trip.exitPhotoUrl.isNotEmpty) trip.exitPhotoUrl,
      if (trip.entryPhotoUrl != null && trip.entryPhotoUrl!.isNotEmpty)
        trip.entryPhotoUrl!,
      for (final s in trip.attachments)
        if (s.photoUrl.isNotEmpty) s.photoUrl,
    ];

    final tempDir = await getTemporaryDirectory();
    for (var i = 0; i < urls.length && files.length < maxFiles; i++) {
      try {
        final path = '${tempDir.path}/fleetreport_${trip.id}_photo_$i.jpg';
        await Dio().download(urls[i], path);
        if (File(path).existsSync()) {
          files.add(XFile(path));
        }
      } catch (_) {
        // Skip unreachable photo.
      }
    }
    return files;
  }

  Future<XFile?> _renderCardPng(Trip trip) async {
    final boundary = _cardBoundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/fleetreport_card_${trip.id}.png');
    await file.writeAsBytes(byteData.buffer.asUint8List());
    return XFile(file.path);
  }

  Future<void> _openShareSheet(Trip trip) async {
    bool includePhotos = true;

    final selection =
        await showModalBottomSheet<({_ShareMode mode, bool includePhotos})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Share Trip Report',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include meter & slip photos'),
                  subtitle: const Text('Up to 10 attachments'),
                  value: includePhotos,
                  onChanged: (v) => setSheetState(() => includePhotos = v),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.image_outlined,
                      color: AppColors.primaryNavy),
                  title: const Text('Share as Image Card'),
                  subtitle:
                      const Text('Branded PNG card + short WhatsApp caption'),
                  onTap: () => Navigator.of(ctx).pop(
                    (mode: _ShareMode.imageCard, includePhotos: includePhotos),
                  ),
                ),
                ListTile(
                  leading:
                      const Icon(Icons.chat_outlined, color: AppColors.success),
                  title: const Text('Share as Text'),
                  subtitle: const Text('Clean formatted WhatsApp message'),
                  onTap: () => Navigator.of(ctx).pop(
                    (mode: _ShareMode.text, includePhotos: includePhotos),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined,
                      color: AppColors.error),
                  title: const Text('Share as PDF'),
                  subtitle: const Text('A4 one-page report with photos'),
                  onTap: () => Navigator.of(ctx).pop(
                    (mode: _ShareMode.pdf, includePhotos: includePhotos),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (selection == null || !mounted) return;
    await _executeShare(trip, selection.mode, selection.includePhotos);
  }

  Future<void> _executeShare(
    Trip trip,
    _ShareMode mode,
    bool includePhotos,
  ) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      final subject = 'FleetReport — ${trip.vehicleRegistration}';
      if (mode == _ShareMode.imageCard) {
        final cardFile = await _renderCardPng(trip);
        final files = <XFile>[
          if (cardFile != null) cardFile,
          if (includePhotos)
            ...await _downloadExtraPhotos(trip,
                maxFiles: cardFile != null ? 9 : 10),
        ];
        final caption = TripReportFormatter.formatCaption(trip);
        if (files.isNotEmpty) {
          await Share.shareXFiles(files, text: caption, subject: subject);
        } else {
          await Share.share(caption, subject: subject);
        }
      } else if (mode == _ShareMode.text) {
        final text = TripReportFormatter.formatForShare(trip);
        if (includePhotos) {
          final files = await _downloadExtraPhotos(trip, maxFiles: 10);
          if (files.isNotEmpty) {
            await Share.shareXFiles(files, text: text, subject: subject);
            return;
          }
        }
        await Share.share(text, subject: subject);
      } else {
        final pdfFile = await TripPdfGenerator.generateTripPdf(
          trip,
          includePhotos: includePhotos,
        );
        await Share.shareXFiles(
          [XFile(pdfFile.path)],
          text: TripReportFormatter.formatCaption(trip),
          subject: subject,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to open Share Sheet. Your trip is safely saved.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = _trip;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip Report'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : trip == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Unable to load trip details.',
                            style: TextStyle(fontSize: 16),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadTrip,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: RepaintBoundary(
                            key: _cardBoundaryKey,
                            child: TripReportCard(trip: trip),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Trip Summary',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    StatusBadge(status: trip.status),
                                  ],
                                ),
                                const Divider(height: 22),
                                InfoRow(
                                  icon: Icons.person_outline_rounded,
                                  label: 'Driver',
                                  value:
                                      '${trip.driverName} (${trip.driverCode})',
                                ),
                                InfoRow(
                                  icon: Icons.directions_car_outlined,
                                  label: 'Vehicle',
                                  value:
                                      '${trip.vehicleRegistration} • ${trip.vehicleName}',
                                ),
                                InfoRow(
                                  icon: Icons.place_outlined,
                                  label: 'Route',
                                  value: trip.routeStops.join(' -> '),
                                ),
                                InfoRow(
                                  icon: Icons.logout_rounded,
                                  label: 'Company Departure (IST)',
                                  value: IstDateFormatter.formatDateTime(
                                    trip.exitAt,
                                  ),
                                ),
                                InfoRow(
                                  icon: Icons.login_rounded,
                                  label: 'Company Arrival (IST)',
                                  value: IstDateFormatter.formatDateTime(
                                    trip.entryAt,
                                  ),
                                ),
                                if (trip.exitKm != null || trip.entryKm != null)
                                  InfoRow(
                                    icon: Icons.speed_outlined,
                                    label: 'Odometer (KM)',
                                    value:
                                        'Start: ${trip.exitKm ?? '-'}  |  End: ${trip.entryKm ?? '-'}',
                                  ),
                                if (trip.startFuelLiters != null ||
                                    trip.endFuelLiters != null)
                                  InfoRow(
                                    icon: Icons.local_gas_station_outlined,
                                    label: 'Fuel (Liters)',
                                    value:
                                        'Start: ${trip.startFuelLiters ?? '-'} L  |  End: ${trip.endFuelLiters ?? '-'} L',
                                  ),
                                if (trip.suggestedAverage != null)
                                  InfoRow(
                                    icon: Icons.auto_awesome_outlined,
                                    label: 'Suggested Average',
                                    value:
                                        '${trip.suggestedAverage!.toStringAsFixed(2)} km/L',
                                  ),
                                if (trip.manualAverage != null)
                                  InfoRow(
                                    icon: Icons.calculate_outlined,
                                    label: 'Reported Average',
                                    value:
                                        '${trip.manualAverage!.toStringAsFixed(2)} km/L',
                                  ),
                                if (trip.distanceKm != null)
                                  InfoRow(
                                    icon: Icons.route_outlined,
                                    label: 'Verified Distance',
                                    value:
                                        '${trip.distanceKm!.toStringAsFixed(1)} km',
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _PhotoSection(
                          title: 'Exit Meter Photograph',
                          imageUrl: trip.exitPhotoUrl,
                        ),
                        if (trip.entryPhotoUrl != null &&
                            trip.entryPhotoUrl!.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _PhotoSection(
                            title: 'Entry Meter Photograph',
                            imageUrl: trip.entryPhotoUrl!,
                          ),
                        ],
                        for (final slip in trip.attachments) ...[
                          const SizedBox(height: 14),
                          _PhotoSection(
                            title: slip.label,
                            imageUrl: slip.photoUrl,
                          ),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed:
                              _isSharing ? null : () => _openShareSheet(trip),
                          icon: _isSharing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                  ),
                                )
                              : const Icon(Icons.share_rounded, size: 20),
                          label: const Text('Share Report (WhatsApp / PDF)'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: () => context.go('/home'),
                          child: const Text('Back to Home'),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
      ),
    );
  }
}

class _PhotoSection extends StatelessWidget {
  const _PhotoSection({required this.title, required this.imageUrl});

  final String title;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return const Center(child: CircularProgressIndicator());
                  },
                  errorBuilder: (_, __, ___) => Container(
                    color: AppColors.background,
                    alignment: Alignment.center,
                    child: const Text(
                      'Unable to load photograph',
                      style: TextStyle(color: AppColors.secondaryText),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
