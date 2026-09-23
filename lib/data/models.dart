import '../core/formatters.dart';

class Profile {
  const Profile({
    required this.id,
    required this.name,
    this.email,
    this.phoneNumber,
    this.photoUrl,
    this.userType,
    this.mentorName,
    this.mentorEmail,
    this.mentorPhoneNumber,
    this.jobRole,
    this.offDays = const [],
    this.company,
    this.companyAddress,
    this.regencyCode,
    this.regencyName,
    this.provinceCode,
    this.provinceName,
    this.startDate,
    this.endDate,
    this.batchName,
    this.batchId,
  });

  final String id;
  final String name;
  final String? email;
  final String? phoneNumber;
  final String? photoUrl;
  final String? userType;
  final String? mentorName;
  final String? mentorEmail;
  final String? mentorPhoneNumber;
  final String? jobRole;
  final List<String> offDays;
  final String? company;
  final String? companyAddress;
  final String? regencyCode;
  final String? regencyName;
  final String? provinceCode;
  final String? provinceName;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? batchName;
  final String? batchId;

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
        id: json['id'] as String,
        name: json['name'] as String? ?? '-',
        email: json['email'] as String?,
        phoneNumber: json['phone_number'] as String?,
        photoUrl: json['photo_url'] as String?,
        userType: json['user_type'] as String?,
        mentorName: json['mentor_name'] as String?,
        mentorEmail: json['mentor_email'] as String?,
        mentorPhoneNumber: json['mentor_phone_number'] as String?,
        jobRole: json['job_role'] as String?,
        offDays: (json['off_days'] as List?)?.cast<String>() ?? const [],
        company: json['internship_company'] as String?,
        companyAddress: json['internship_company_address'] as String?,
        regencyCode: json['internship_location_regency_code'] as String?,
        regencyName: json['internship_location_regency_name'] as String?,
        provinceCode: json['internship_location_province_code'] as String?,
        provinceName: json['internship_location_province_name'] as String?,
        startDate: parseIsoDate(json['internship_start_date'] as String?),
        endDate: parseIsoDate(json['internship_end_date'] as String?),
        batchName: json['internship_batch_name'] as String?,
        batchId: json['internship_batch_id'] as String?,
      );
}

class HomeStatus {
  const HomeStatus({
    required this.date,
    this.activeInternship = false,
    this.isHoliday = false,
    this.isScheduledOffDay = false,
    this.hasAttendance = false,
  });

  final DateTime? date;
  final bool activeInternship;
  final bool isHoliday;
  final bool isScheduledOffDay;
  final bool hasAttendance;

  factory HomeStatus.fromJson(Map<String, dynamic> json) => HomeStatus(
        date: parseIsoDate(json['date'] as String?),
        activeInternship: json['active_internship'] as bool? ?? false,
        isHoliday: json['is_holiday'] as bool? ?? false,
        isScheduledOffDay: json['is_scheduled_off_day'] as bool? ?? false,
        hasAttendance: json['has_attendance'] as bool? ?? false,
      );
}

class Attendance {
  const Attendance({
    required this.id,
    required this.date,
    required this.status,
    this.approvalStatus,
  });

  final int id;
  final DateTime date;
  final String status;
  final String? approvalStatus;

  factory Attendance.fromJson(Map<String, dynamic> json) => Attendance(
        id: (json['id'] as num?)?.toInt() ?? 0,
        date: parseIsoDate(json['date'] as String?) ?? DateTime.now(),
        status: json['status'] as String? ?? 'UNKNOWN',
        approvalStatus: json['approval_status'] as String?,
      );
}

class DailyLog {
  const DailyLog({
    required this.id,
    required this.date,
    required this.state,
    this.activityLog,
    this.lessonLearned,
    this.obstacles,
    this.reviewedAt,
  });

  final int id;
  final DateTime date;
  final String state;
  final String? activityLog;
  final String? lessonLearned;
  final String? obstacles;
  final DateTime? reviewedAt;

  factory DailyLog.fromJson(Map<String, dynamic> json) => DailyLog(
        id: (json['id'] as num?)?.toInt() ?? 0,
        date: parseIsoDate(json['date'] as String?) ?? DateTime.now(),
        state: json['state'] as String? ?? 'UNKNOWN',
        activityLog: json['activity_log'] as String?,
        lessonLearned: json['lesson_learned'] as String?,
        obstacles: json['obstacles'] as String?,
        reviewedAt: parseIsoMoment(json['reviewed_at'] as String?),
      );
}

class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    this.content = '',
    this.type,
    this.createdAt,
  });

  final int id;
  final String title;
  final String content;
  final String? type;
  final DateTime? createdAt;

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        id: (json['id'] as num).toInt(),
        title: json['title'] as String? ?? '-',
        content: json['content'] as String? ?? '',
        type: json['type'] as String?,
        createdAt: parseIsoMoment(json['created_at'] as String?),
      );
}

class Holiday {
  const Holiday({
    required this.id,
    required this.date,
    required this.name,
    this.scope,
    this.provinceCode,
    this.regencyCode,
  });

  final int id;
  final DateTime date;
  final String name;
  final String? scope;
  final String? provinceCode;
  final String? regencyCode;

  factory Holiday.fromJson(Map<String, dynamic> json) => Holiday(
        id: (json['id'] as num?)?.toInt() ?? 0,
        date: parseIsoDate(json['date'] as String?) ?? DateTime.now(),
        name: json['name'] as String? ?? '-',
        scope: json['scope'] as String?,
        provinceCode: json['province_code'] as String?,
        regencyCode: json['regency_code'] as String?,
      );
}

class ClaimsReadiness {
  const ClaimsReadiness({
    required this.ready,
    this.periodStart,
    this.periodEnd,
    this.windowOpensAt,
    this.windowClosesAt,
    this.blockers = const [],
  });

  final bool ready;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime? windowOpensAt;
  final DateTime? windowClosesAt;
  final List<String> blockers;

  factory ClaimsReadiness.fromJson(Map<String, dynamic> json) {
    final window = json['submission_window'] as Map<String, dynamic>?;
    final blockers = (json['blockers'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map((item) => item['message'] as String? ?? '')
            .where((message) => message.isNotEmpty)
            .toList() ??
        const <String>[];
    return ClaimsReadiness(
      ready: json['ready'] as bool? ?? false,
      periodStart: parseIsoDate(json['period_start'] as String?),
      periodEnd: parseIsoDate(json['period_end'] as String?),
      windowOpensAt: parseIsoMoment(window?['opens_at'] as String?),
      windowClosesAt: parseIsoMoment(window?['closes_at'] as String?),
      blockers: blockers,
    );
  }
}
