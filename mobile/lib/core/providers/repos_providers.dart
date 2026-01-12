import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_database/firebase_database.dart';
import '../../repositories/payment_repo.dart';
import '../../repositories/user_repo.dart';
import '../../repositories/package_repo.dart';
import '../../repositories/registration_repo.dart';
import '../../repositories/trainer_repo.dart';
import '../../repositories/schedule_repo.dart';
import '../../repositories/checkin_repo.dart';
import '../../repositories/notification_repo.dart';

/// Realtime Database instance
final dbProvider = Provider<DatabaseReference>(
  (ref) => FirebaseDatabase.instance.ref(),
);

final userRepoProvider =
    Provider((ref) => UserRepo(ref.watch(dbProvider)));

final packageRepoProvider =
    Provider((ref) => PackageRepo(ref.watch(dbProvider)));

final registrationRepoProvider =
    Provider((ref) => RegistrationRepo(ref.watch(dbProvider)));

final trainerRepoProvider =
    Provider((ref) => TrainerRepo(ref.watch(dbProvider)));

final scheduleRepoProvider =
    Provider((ref) => ScheduleRepo(ref.watch(dbProvider)));

final checkinRepoProvider =
    Provider((ref) => CheckinRepo(ref.watch(dbProvider)));

final notificationRepoProvider =
    Provider((ref) => NotificationRepo(ref.watch(dbProvider)));
final paymentRepoProvider =
    Provider((ref) => PaymentRepo(ref.watch(dbProvider)));