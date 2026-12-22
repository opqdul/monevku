import '../core/formatters.dart';

class Profile {
  const Profile({
    required this.id,
    required this.name,
    this.email,
    this.phoneNumber,
    this.photoUrl,
    this.userType,
    this.activeInternship = true,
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
  final bool activeInternship;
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

  String get unitLabel => [company, jobRole]
      .whereType<String>()
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .join(' · ');

  factory Profile.fromJson(Map<String, dynamic> json) {
    final statusMap = json['participant_status'];
    final active = statusMap is Map
        ? (statusMap['active_internship'] as bool? ?? true)
        : true;
    return Profile(
      id: '${json['id'] ?? ''}',
      name: json['name'] as String? ?? '-',
      email: json['email'] as String?,
      phoneNumber: json['phone_number'] as String?,
      photoUrl: json['photo_url'] as String?,
      userType: json['user_type'] as String?,
      activeInternship: active,
      mentorName: json['mentor_name'] as String?,
      mentorEmail: json['mentor_email'] as String?,
      mentorPhoneNumber: json['mentor_phone_number'] as String?,
      jobRole: json['job_role'] as String?,
      offDays: (json['off_days'] as List?)
              ?.map((item) => '$item')
              .toList(growable: false) ??
          const [],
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
    this.leaveReason,
    this.reviewedAt,
  });

  final int id;
  final DateTime date;
  final String status;
  final String? approvalStatus;
  final String? leaveReason;
  final DateTime? reviewedAt;

  factory Attendance.fromJson(Map<String, dynamic> json) => Attendance(
        id: (json['id'] as num?)?.toInt() ?? 0,
        date: parseIsoDate(json['date'] as String?) ?? DateTime.now(),
        status: json['status'] as String? ?? 'UNKNOWN',
        approvalStatus: json['approval_status'] as String?,
        leaveReason: json['leave_reason'] as String?,
        reviewedAt: parseIsoMoment(json['reviewed_at'] as String?),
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
    this.type,
    this.scope,
    this.provinceCode,
    this.regencyCode,
    this.justification,
  });

  final int id;
  final DateTime date;
  final String name;
  final String? type;
  final String? scope;
  final String? provinceCode;
  final String? regencyCode;
  final String? justification;

  /// Menentukan apakah hari libur berlaku di wilayah peserta magang sesuai
  /// aturan resmi MagangHub (`NATIONAL`, `PROVINCE`, atau `REGENCY`).
  bool appliesTo({String? provinceCode, String? regencyCode}) {
    final normScope = scope?.trim().toUpperCase();
    if (normScope == null || normScope.isEmpty || normScope == 'NATIONAL') {
      return true;
    }
    if (normScope == 'PROVINCE') {
      final target = provinceCode?.trim();
      final own = this.provinceCode?.trim();
      return target != null && target.isNotEmpty && own == target;
    }
    if (normScope == 'REGENCY') {
      final target = regencyCode?.trim();
      final own = this.regencyCode?.trim();
      return target != null && target.isNotEmpty && own == target;
    }
    return false;
  }

  String get scopeLabel => switch (scope?.trim().toUpperCase()) {
        'NATIONAL' => 'Nasional',
        'PROVINCE' => 'Provinsi',
        'REGENCY' => 'Kabupaten/Kota',
        _ => 'Nasional',
      };

  factory Holiday.fromJson(Map<String, dynamic> json) => Holiday(
        id: (json['id'] as num?)?.toInt() ?? 0,
        date: parseIsoDate(json['date'] as String?) ?? DateTime.now(),
        name: json['name'] as String? ?? '-',
        type: json['type'] as String?,
        scope: json['scope'] as String?,
        provinceCode: json['province_code'] as String?,
        regencyCode: json['regency_code'] as String?,
        justification: json['justification'] as String?,
      );
}

class ClaimSummary {
  const ClaimSummary({
    required this.id,
    this.result,
    this.submittedAt,
    this.totalWorkingDays = 0,
    this.payableDays = 0,
    this.presentDays = 0,
    this.paidLeaveDays = 0,
    this.unpaidLeaveDays = 0,
    this.absentDays = 0,
    this.rejectedDays = 0,
    this.missingDays = 0,
    this.ineligibleDays = 0,
  });

  final int id;
  final String? result;
  final DateTime? submittedAt;
  final int totalWorkingDays;
  final int payableDays;
  final int presentDays;
  final int paidLeaveDays;
  final int unpaidLeaveDays;
  final int absentDays;
  final int rejectedDays;
  final int missingDays;
  final int ineligibleDays;

  /// Persentase dibayar sesuai aturan resmi MagangHub (dibulatkan ke bawah).
  int get paidPercent =>
      totalWorkingDays <= 0 ? 0 : (payableDays * 100) ~/ totalWorkingDays;

  factory ClaimSummary.fromJson(Map<String, dynamic> json) => ClaimSummary(
        id: (json['id'] as num?)?.toInt() ?? 0,
        result: json['result'] as String?,
        submittedAt: parseIsoMoment(json['submitted_at'] as String?),
        totalWorkingDays: (json['total_working_days'] as num?)?.toInt() ?? 0,
        payableDays: (json['payable_days'] as num?)?.toInt() ?? 0,
        presentDays: (json['present_days'] as num?)?.toInt() ?? 0,
        paidLeaveDays: (json['paid_leave_days'] as num?)?.toInt() ?? 0,
        unpaidLeaveDays: (json['unpaid_leave_days'] as num?)?.toInt() ?? 0,
        absentDays: (json['absent_days'] as num?)?.toInt() ?? 0,
        rejectedDays: (json['rejected_days'] as num?)?.toInt() ?? 0,
        missingDays: (json['missing_days'] as num?)?.toInt() ?? 0,
        ineligibleDays: (json['ineligible_days'] as num?)?.toInt() ?? 0,
      );
}

class ClaimsReadiness {
  const ClaimsReadiness({
    required this.ready,
    this.periodStart,
    this.periodEnd,
    this.windowOpensAt,
    this.windowClosesAt,
    this.isWindowOpen = false,
    this.bankAccountReady,
    this.agreementReady,
    this.finalSurveyRequired = false,
    this.finalSurveyAnswered = false,
    this.mentorFinalSurveyRequired = false,
    this.mentorFinalSurveyAnswered = false,
    this.blockers = const [],
  });

  final bool ready;
  final DateTime? periodStart;
  final DateTime? periodEnd;
  final DateTime? windowOpensAt;
  final DateTime? windowClosesAt;
  final bool isWindowOpen;
  final bool? bankAccountReady;
  final bool? agreementReady;
  final bool finalSurveyRequired;
  final bool finalSurveyAnswered;
  final bool mentorFinalSurveyRequired;
  final bool mentorFinalSurveyAnswered;
  final List<String> blockers;

  factory ClaimsReadiness.fromJson(Map<String, dynamic> json) {
    final window = json['submission_window'] as Map<String, dynamic>?;
    final reqs = json['requirements'] as Map<String, dynamic>?;
    final survey = json['final_survey'] as Map<String, dynamic>?;
    final blockers = (json['blockers'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .map((item) => item['message'] as String? ?? '')
            .where((message) => message.isNotEmpty)
            .toList(growable: false) ??
        const <String>[];
    return ClaimsReadiness(
      ready: json['ready'] as bool? ?? false,
      periodStart: parseIsoDate(json['period_start'] as String?),
      periodEnd: parseIsoDate(json['period_end'] as String?),
      windowOpensAt: parseIsoMoment(window?['opens_at'] as String?),
      windowClosesAt: parseIsoMoment(window?['closes_at'] as String?),
      isWindowOpen: window?['is_open'] as bool? ?? false,
      bankAccountReady: reqs?['bank_account'] as bool?,
      agreementReady: reqs?['internship_agreement'] as bool?,
      finalSurveyRequired: survey?['required'] as bool? ?? false,
      finalSurveyAnswered: survey?['participant_answered'] as bool? ?? false,
      mentorFinalSurveyRequired: survey?['mentor_required'] as bool? ?? false,
      mentorFinalSurveyAnswered: survey?['mentor_answered'] as bool? ?? false,
      blockers: blockers,
    );
  }
}
