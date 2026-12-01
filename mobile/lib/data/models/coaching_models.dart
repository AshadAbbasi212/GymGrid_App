import '../../core/utils/formatters.dart';

class TrainerAvailabilityModel {
  const TrainerAvailabilityModel({
    required this.id,
    required this.trainerId,
    required this.gymId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.isActive,
  });

  final int id;
  final int trainerId;
  final int gymId;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final bool isActive;

  factory TrainerAvailabilityModel.fromJson(Map<String, dynamic> json) {
    return TrainerAvailabilityModel(
      id: (json['id'] as num).toInt(),
      trainerId: (json['trainer_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      dayOfWeek: (json['day_of_week'] as num).toInt(),
      startTime: json['start_time'] as String? ?? '09:00',
      endTime: json['end_time'] as String? ?? '17:00',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class TrainerModel {
  const TrainerModel({
    required this.id,
    required this.userId,
    required this.gymId,
    required this.gymName,
    required this.gymCurrency,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.phone,
    required this.specialty,
    this.bio,
    required this.hourlyRate,
    required this.experienceYears,
    required this.isAvailableForBooking,
    required this.isActive,
    required this.assignedMembersCount,
    this.availabilities = const [],
  });

  final int id;
  final int userId;
  final int gymId;
  final String gymName;
  final String gymCurrency;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final String phone;
  final String specialty;
  final String? bio;
  final double hourlyRate;
  final int experienceYears;
  final bool isAvailableForBooking;
  final bool isActive;
  final int assignedMembersCount;
  final List<TrainerAvailabilityModel> availabilities;

  factory TrainerModel.fromJson(Map<String, dynamic> json) {
    final rawSlots = (json['availabilities'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    return TrainerModel(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      gymName: json['gym_name'] as String? ?? '',
      gymCurrency: json['gym_currency'] as String? ?? 'USD',
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      specialty: json['specialty'] as String? ?? '',
      bio: json['bio'] as String?,
      hourlyRate: parseDecimal(json['hourly_rate']),
      experienceYears: (json['experience_years'] as num?)?.toInt() ?? 0,
      isAvailableForBooking: json['is_available_for_booking'] as bool? ?? true,
      isActive: json['is_active'] as bool? ?? true,
      assignedMembersCount: (json['assigned_members_count'] as num?)?.toInt() ?? 0,
      availabilities: rawSlots.map(TrainerAvailabilityModel.fromJson).toList(),
    );
  }
}

class TrainerBookingModel {
  const TrainerBookingModel({
    required this.id,
    required this.gymId,
    required this.trainerId,
    required this.trainerName,
    required this.trainerSpecialty,
    required this.memberId,
    required this.memberName,
    required this.memberEmail,
    this.sessionDate,
    required this.startTime,
    required this.durationMinutes,
    required this.status,
    this.goalNotes,
    this.trainerNotes,
  });

  final int id;
  final int gymId;
  final int trainerId;
  final String trainerName;
  final String trainerSpecialty;
  final int memberId;
  final String memberName;
  final String memberEmail;
  final DateTime? sessionDate;
  final String startTime;
  final int durationMinutes;
  final String status;
  final String? goalNotes;
  final String? trainerNotes;

  factory TrainerBookingModel.fromJson(Map<String, dynamic> json) {
    return TrainerBookingModel(
      id: (json['id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      trainerId: (json['trainer_id'] as num).toInt(),
      trainerName: json['trainer_name'] as String? ?? '',
      trainerSpecialty: json['trainer_specialty'] as String? ?? '',
      memberId: (json['member_id'] as num).toInt(),
      memberName: json['member_name'] as String? ?? '',
      memberEmail: json['member_email'] as String? ?? '',
      sessionDate: parseDateTime(json['session_date']),
      startTime: json['start_time'] as String? ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 60,
      status: json['status'] as String? ?? 'pending',
      goalNotes: json['goal_notes'] as String?,
      trainerNotes: json['trainer_notes'] as String?,
    );
  }
}

class TrainerPortalModel {
  const TrainerPortalModel({
    required this.trainer,
    required this.assignedMembersCount,
    required this.pendingBookingsCount,
    required this.confirmedBookingsCount,
  });

  final TrainerModel trainer;
  final int assignedMembersCount;
  final int pendingBookingsCount;
  final int confirmedBookingsCount;

  factory TrainerPortalModel.fromJson(Map<String, dynamic> json) {
    return TrainerPortalModel(
      trainer: TrainerModel.fromJson(json['trainer'] as Map<String, dynamic>),
      assignedMembersCount: (json['assigned_members_count'] as num?)?.toInt() ?? 0,
      pendingBookingsCount: (json['pending_bookings_count'] as num?)?.toInt() ?? 0,
      confirmedBookingsCount: (json['confirmed_bookings_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class BodyProfileModel {
  const BodyProfileModel({
    required this.id,
    required this.memberId,
    required this.weightKg,
    required this.heightCm,
    this.age,
    required this.fitnessGoal,
    required this.experienceLevel,
    required this.workoutDaysPerWeek,
    this.injuriesOrNotes,
    required this.bmi,
    required this.bmiCategory,
  });

  final int id;
  final int memberId;
  final double weightKg;
  final double heightCm;
  final int? age;
  final String fitnessGoal;
  final String experienceLevel;
  final int workoutDaysPerWeek;
  final String? injuriesOrNotes;
  final double bmi;
  final String bmiCategory;

  factory BodyProfileModel.fromJson(Map<String, dynamic> json) {
    return BodyProfileModel(
      id: (json['id'] as num).toInt(),
      memberId: (json['member_id'] as num).toInt(),
      weightKg: parseDecimal(json['weight_kg']),
      heightCm: parseDecimal(json['height_cm']),
      age: (json['age'] as num?)?.toInt(),
      fitnessGoal: json['fitness_goal'] as String? ?? 'general_fitness',
      experienceLevel: json['experience_level'] as String? ?? 'beginner',
      workoutDaysPerWeek: (json['workout_days_per_week'] as num?)?.toInt() ?? 4,
      injuriesOrNotes: json['injuries_or_notes'] as String?,
      bmi: parseDecimal(json['bmi']),
      bmiCategory: json['bmi_category'] as String? ?? '',
    );
  }
}

class WorkoutLogModel {
  const WorkoutLogModel({
    required this.id,
    required this.memberId,
    required this.gymId,
    this.workoutDate,
    required this.workoutType,
    required this.muscleGroups,
    required this.exercisesSummary,
    required this.durationMinutes,
    this.caloriesBurned,
    this.notes,
  });

  final int id;
  final int memberId;
  final int gymId;
  final DateTime? workoutDate;
  final String workoutType;
  final String muscleGroups;
  final String exercisesSummary;
  final int durationMinutes;
  final int? caloriesBurned;
  final String? notes;

  factory WorkoutLogModel.fromJson(Map<String, dynamic> json) {
    return WorkoutLogModel(
      id: (json['id'] as num).toInt(),
      memberId: (json['member_id'] as num).toInt(),
      gymId: (json['gym_id'] as num).toInt(),
      workoutDate: parseDateTime(json['workout_date']),
      workoutType: json['workout_type'] as String? ?? '',
      muscleGroups: json['muscle_groups'] as String? ?? '',
      exercisesSummary: json['exercises_summary'] as String? ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 45,
      caloriesBurned: (json['calories_burned'] as num?)?.toInt(),
      notes: json['notes'] as String?,
    );
  }
}

class WorkoutSplitRecommendation {
  const WorkoutSplitRecommendation({
    required this.title,
    required this.workoutType,
    required this.muscleGroups,
    required this.exercisesSummary,
    required this.durationMinutes,
    required this.estimatedCalories,
    required this.rationale,
  });

  final String title;
  final String workoutType;
  final String muscleGroups;
  final String exercisesSummary;
  final int durationMinutes;
  final int estimatedCalories;
  final String rationale;

  factory WorkoutSplitRecommendation.fromJson(Map<String, dynamic> json) {
    return WorkoutSplitRecommendation(
      title: json['title'] as String? ?? '',
      workoutType: json['workout_type'] as String? ?? '',
      muscleGroups: json['muscle_groups'] as String? ?? '',
      exercisesSummary: json['exercises_summary'] as String? ?? '',
      durationMinutes: (json['duration_minutes'] as num?)?.toInt() ?? 45,
      estimatedCalories: (json['estimated_calories'] as num?)?.toInt() ?? 300,
      rationale: json['rationale'] as String? ?? '',
    );
  }
}

class FitnessRecommendationModel {
  const FitnessRecommendationModel({
    required this.generatedBy,
    required this.summary,
    this.bmi,
    this.bmiCategory,
    required this.dailyCalorieTarget,
    required this.proteinTargetG,
    required this.todaysFocus,
    required this.weeklyPlan,
  });

  final String generatedBy;
  final String summary;
  final double? bmi;
  final String? bmiCategory;
  final int dailyCalorieTarget;
  final int proteinTargetG;
  final WorkoutSplitRecommendation todaysFocus;
  final List<WorkoutSplitRecommendation> weeklyPlan;

  factory FitnessRecommendationModel.fromJson(Map<String, dynamic> json) {
    final rawWeekly = (json['weekly_plan'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    return FitnessRecommendationModel(
      generatedBy: json['generated_by'] as String? ?? 'ai',
      summary: json['summary'] as String? ?? '',
      bmi: parseNullableDecimal(json['bmi']),
      bmiCategory: json['bmi_category'] as String?,
      dailyCalorieTarget: (json['daily_calorie_target'] as num?)?.toInt() ?? 2200,
      proteinTargetG: (json['protein_target_g'] as num?)?.toInt() ?? 140,
      todaysFocus: WorkoutSplitRecommendation.fromJson(
        json['todays_focus'] as Map<String, dynamic>,
      ),
      weeklyPlan: rawWeekly.map(WorkoutSplitRecommendation.fromJson).toList(),
    );
  }
}

class FitnessStatsModel {
  const FitnessStatsModel({
    required this.workoutsThisWeek,
    required this.totalWorkouts,
    required this.currentStreakDays,
    this.lastWorkoutType,
    this.muscleCounts = const {},
  });

  final int workoutsThisWeek;
  final int totalWorkouts;
  final int currentStreakDays;
  final String? lastWorkoutType;
  final Map<String, int> muscleCounts;

  factory FitnessStatsModel.fromJson(Map<String, dynamic> json) {
    final rawCounts = json['muscle_counts'] as Map<String, dynamic>? ?? const {};
    return FitnessStatsModel(
      workoutsThisWeek: (json['workouts_this_week'] as num?)?.toInt() ?? 0,
      totalWorkouts: (json['total_workouts'] as num?)?.toInt() ?? 0,
      currentStreakDays: (json['current_streak_days'] as num?)?.toInt() ?? 0,
      lastWorkoutType: json['last_workout_type'] as String?,
      muscleCounts: rawCounts.map((k, v) => MapEntry(k, (v as num).toInt())),
    );
  }
}

class FitnessDashboardModel {
  const FitnessDashboardModel({this.profile, required this.stats});

  final BodyProfileModel? profile;
  final FitnessStatsModel stats;

  factory FitnessDashboardModel.fromJson(Map<String, dynamic> json) {
    return FitnessDashboardModel(
      profile: json['profile'] is Map<String, dynamic>
          ? BodyProfileModel.fromJson(json['profile'] as Map<String, dynamic>)
          : null,
      stats: FitnessStatsModel.fromJson(json['stats'] as Map<String, dynamic>),
    );
  }
}

class TrainerMemberProgressModel {
  const TrainerMemberProgressModel({
    required this.memberId,
    required this.memberName,
    required this.memberEmail,
    this.planName,
    this.bodyProfile,
    required this.recentWorkouts,
    required this.stats,
  });

  final int memberId;
  final String memberName;
  final String memberEmail;
  final String? planName;
  final BodyProfileModel? bodyProfile;
  final List<WorkoutLogModel> recentWorkouts;
  final FitnessStatsModel stats;

  factory TrainerMemberProgressModel.fromJson(Map<String, dynamic> json) {
    final rawWorkouts = (json['recent_workouts'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    return TrainerMemberProgressModel(
      memberId: (json['member_id'] as num).toInt(),
      memberName: json['member_name'] as String? ?? '',
      memberEmail: json['member_email'] as String? ?? '',
      planName: json['plan_name'] as String?,
      bodyProfile: json['body_profile'] is Map<String, dynamic>
          ? BodyProfileModel.fromJson(json['body_profile'] as Map<String, dynamic>)
          : null,
      recentWorkouts: rawWorkouts.map(WorkoutLogModel.fromJson).toList(),
      stats: FitnessStatsModel.fromJson(json['stats'] as Map<String, dynamic>),
    );
  }
}
