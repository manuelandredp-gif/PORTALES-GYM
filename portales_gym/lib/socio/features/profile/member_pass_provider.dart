import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/failure.dart';
import '../../../core/models/achievement.dart';
import '../../../core/models/attendance_history.dart';
import '../../../core/models/member_context.dart';
import '../../../data/feature_providers.dart';
import '../../../data/providers.dart';

final memberPassProvider = FutureProvider.autoDispose<MemberPassData>((
  ref,
) async {
  final uid = await ref.watch(identidadSesionProvider.future);
  if (!ref.mounted) throw const SesionNecesaria();
  final member = await ref.watch(memberContextProvider.future);
  if (!ref.mounted ||
      uid == null ||
      member.id != uid ||
      ref.read(identidadSesionProvider).value != uid) {
    throw const SesionNecesaria();
  }
  unawaited(
    ref
        .read(achievementRepositoryProvider)
        .recordEvent(memberId: uid, event: AchievementEvent.cardViewed),
  );
  return MemberPassData(
    member: member,
    today: gymToday(ref.watch(clockProvider), timezone: member.gymTimezone),
  );
}, retry: (_, _) => null);

class MemberPassData {
  MemberPassData({required this.member, required DateTime today}) {
    final parts = member.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty);
    initials = parts.isEmpty
        ? 'PG'
        : parts
              .take(2)
              .map((part) => String.fromCharCode(part.runes.first))
              .join()
              .toUpperCase();
    final photo = Uri.tryParse(member.avatarUrl ?? '');
    avatar = photo?.scheme == 'https' && photo!.host.isNotEmpty
        ? photo.toString()
        : null;
    final code = member.memberCode?.trim();
    memberCode = code == null || code.isEmpty ? null : code;
    qr = memberCode == null
        ? null
        : jsonEncode({
            'type': 'member_identity',
            'gym_id': member.gymId,
            'member_code': memberCode,
          });
    active = member.hasAccess(today);
    status = member.isStaff || member.role == 'coach'
        ? 'Equipo del gimnasio'
        : active
        ? member.membershipStatus == 'por_vencer'
              ? 'Por vencer'
              : 'Membresía vigente'
        : member.membershipStart?.isAfter(
                DateTime(today.year, today.month, today.day),
              ) ==
              true
        ? 'Próximamente'
        : 'Sin membresía vigente';
    validUntil = member.membershipEnd == null
        ? 'Consulta en recepción'
        : attendanceDateLabel(member.membershipEnd!);
  }
  final MemberContext member;
  late final String initials, status, validUntil;
  late final String? avatar, memberCode, qr;
  late final bool active;
}
