import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:frontend/features/events/models/event.dart';
import 'package:frontend/shared/widgets/motion_primitives.dart';

class EventCard extends StatelessWidget {
  final Event event;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onFavoriteToggle;
  final String? registrationStatus;

  const EventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.isFavorite = false,
    this.onFavoriteToggle,
    this.registrationStatus,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final localDate = event.eventDate.toLocal();
    final monthLabel = DateFormat('MMM').format(localDate).toUpperCase();
    final dayLabel = DateFormat('dd').format(localDate);
    final timeLabel = DateFormat('EEE • h:mm a').format(localDate);

    final int remainingSeats = event.capacity - event.registeredCount;
    final bool isFull = remainingSeats <= 0;
    final double occupancy = event.capacity > 0
        ? (event.registeredCount / event.capacity).clamp(0.0, 1.0)
        : 0.0;
    final bool isRegisteredConfirmed =
        registrationStatus == 'confirmed' || registrationStatus == 'checked_in';
    final bool isPending = registrationStatus == 'pending';
    final bool isWaitlisted = registrationStatus == 'waitlisted';
    final bool isCancelled = registrationStatus == 'cancelled';
    final bool isRejected = registrationStatus == 'rejected';
    final bool canInteract = isRegisteredConfirmed ||
        isPending ||
        isWaitlisted ||
        isRejected ||
        (event.isRegistrationOpen && (!isFull || event.allowWaitlist));

    final Color barColor = isFull
        ? (event.allowWaitlist ? AppPalette.amber : AppPalette.crimson)
        : occupancy > 0.78
            ? AppPalette.amber
            : AppPalette.violet;

    return TactileScale(
      onTap: onTap,
      pressedScale: 0.985,
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isDark ? AppPalette.obsidianBorder : AppPalette.lightBorder,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.06),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Hero(
              tag: 'event_image_${event.id}',
              child: Material(
                color: Colors.transparent,
                child: EventVisualBanner(
                  category: event.category,
                  height: 158,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Frosted Date Badge
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                child: Container(
                                  width: 50,
                                  padding: const EdgeInsets.symmetric(vertical: 7),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.42),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.2),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        monthLabel,
                                        style: GoogleFonts.spaceGrotesk(
                                          color: AppPalette.mint,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                      Text(
                                        dayLabel,
                                        style: GoogleFonts.spaceGrotesk(
                                          color: Colors.white,
                                          fontSize: 18,
                                          height: 1.05,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                if (event.isPrivate) ...[
                                  const StatusPill(
                                    label: 'PRIVATE',
                                    color: Color(0xFF0F172A),
                                    icon: Icons.lock_rounded,
                                    solid: true,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                // Tactile Bookmark Button
                                GestureDetector(
                                  onTap: onFavoriteToggle,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(13),
                                    child: BackdropFilter(
                                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 220),
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: isFavorite
                                              ? AppPalette.violet.withValues(alpha: 0.9)
                                              : Colors.black.withValues(alpha: 0.4),
                                          borderRadius: BorderRadius.circular(13),
                                          border: Border.all(
                                            color: Colors.white.withValues(alpha: 0.22),
                                          ),
                                        ),
                                        child: AnimatedSwitcher(
                                          duration: const Duration(milliseconds: 220),
                                          transitionBuilder: (child, anim) =>
                                              ScaleTransition(scale: anim, child: child),
                                          child: Icon(
                                            isFavorite
                                                ? Icons.bookmark_rounded
                                                : Icons.bookmark_border_rounded,
                                            key: ValueKey(isFavorite),
                                            color: Colors.white,
                                            size: 19,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Text(
                                    event.category.toUpperCase(),
                                    style: GoogleFonts.spaceGrotesk(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            StatusPill(
                              label: isRegisteredConfirmed
                                  ? (registrationStatus == 'checked_in'
                                      ? 'CHECKED IN'
                                      : (event.isPrivate
                                          ? 'APPROVED'
                                          : 'REGISTERED'))
                                  : isPending
                                      ? 'PENDING'
                                      : isWaitlisted
                                          ? 'WAITLISTED'
                                          : isCancelled
                                              ? 'CANCELLED'
                                              : isRejected
                                                  ? 'REJECTED'
                                                  : !event.isRegistrationOpen
                                                      ? 'CLOSED'
                                                      : isFull && event.allowWaitlist
                                                          ? 'WAITLIST'
                                                          : isFull
                                                              ? 'SOLD OUT'
                                                              : '$remainingSeats LEFT',
                              color: isRegisteredConfirmed
                                  ? AppPalette.emerald
                                  : isPending || isWaitlisted
                                      ? AppPalette.amber
                                      : isCancelled || isRejected
                                          ? AppPalette.crimson
                                          : !event.isRegistrationOpen
                                              ? AppPalette.crimson
                                              : isFull && event.allowWaitlist
                                                  ? AppPalette.amber
                                                  : isFull
                                                      ? AppPalette.crimson
                                                      : AppPalette.emerald,
                              showDot: isRegisteredConfirmed ||
                                  (event.isRegistrationOpen &&
                                      !isFull &&
                                      registrationStatus == null),
                              solid: true,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.name,
                    style: theme.textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 15,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        timeLabel,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_rounded,
                        size: 15,
                        color: AppPalette.mint,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          event.location,
                          style: theme.textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${event.registeredCount} / ${event.capacity} attending',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        '${(occupancy * 100).round()}%',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: barColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.easeOutCubic,
                    tween: Tween<double>(begin: 0, end: occupancy),
                    builder: (context, value, _) {
                      return Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: value.clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              gradient: LinearGradient(
                                colors: [barColor, AppPalette.mint],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: GradientButton(
                          label: isRegisteredConfirmed
                              ? (registrationStatus == 'checked_in'
                                  ? 'View Used Pass'
                                  : 'View Your Pass')
                              : isPending
                                  ? 'Pending Approval'
                                  : isWaitlisted
                                      ? 'View Waitlist Status'
                                      : isRejected
                                          ? 'View Status'
                                          : !event.isRegistrationOpen
                                              ? 'Registration Closed'
                                              : isFull && event.allowWaitlist
                                                  ? (isCancelled
                                                      ? 'Join Waitlist Again'
                                                      : 'Join Waitlist')
                                                  : isFull
                                                      ? 'Sold Out'
                                                      : (isCancelled
                                                          ? 'Register Again'
                                                          : 'Explore Event'),
                          icon: isRegisteredConfirmed
                              ? Icons.qr_code_2_rounded
                              : isPending
                                  ? Icons.hourglass_top_rounded
                                  : isWaitlisted
                                      ? Icons.queue_rounded
                                      : isRejected
                                          ? Icons.block_rounded
                                          : !event.isRegistrationOpen
                                              ? Icons.lock_clock_rounded
                                              : isFull && event.allowWaitlist
                                                  ? Icons.queue_rounded
                                                  : Icons.arrow_forward_rounded,
                          height: 44,
                          borderRadius: 13,
                          colors: isRegisteredConfirmed
                              ? const [Color(0xFF10B981), Color(0xFF0D9488)]
                              : isPending || (isFull && event.allowWaitlist)
                                  ? const [Color(0xFFF59E0B), Color(0xFFEA580C)]
                                  : isRejected
                                      ? const [Color(0xFF64748B), Color(0xFF475569)]
                                      : null,
                          onPressed: canInteract ? onTap : null,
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
