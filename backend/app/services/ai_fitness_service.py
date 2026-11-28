import json
from datetime import timedelta
from decimal import Decimal

import httpx

from app.core.config import settings
from app.models.coaching import MemberBodyProfile, WorkoutLog
from app.models.enums import ExperienceLevel, FitnessGoal
from app.schemas.coaching import (
    FitnessRecommendationResponse,
    FitnessStatsRead,
    WorkoutSplitRecommendation,
)
from app.services.serializers import today_utc


def compute_bmi(weight_kg: Decimal, height_cm: Decimal) -> tuple[Decimal, str]:
    height_m = height_cm / Decimal("100")
    bmi = (weight_kg / (height_m * height_m)).quantize(Decimal("0.1"))
    if bmi < Decimal("18.5"):
        category = "Underweight"
    elif bmi < Decimal("25.0"):
        category = "Normal Weight"
    elif bmi < Decimal("30.0"):
        category = "Overweight"
    else:
        category = "Obese"
    return bmi, category


def compute_fitness_stats(logs: list[WorkoutLog]) -> FitnessStatsRead:
    today = today_utc()
    week_start = today - timedelta(days=6)
    workouts_this_week = sum(1 for log in logs if week_start <= log.workout_date <= today)

    logged_dates = sorted({log.workout_date for log in logs}, reverse=True)
    streak = 0
    cursor = today if today in logged_dates else today - timedelta(days=1)
    logged_set = set(logged_dates)
    while cursor in logged_set:
        streak += 1
        cursor -= timedelta(days=1)

    muscle_counts: dict[str, int] = {}
    for log in logs:
        label = (log.workout_type or "Other").strip()
        if label:
            muscle_counts[label] = muscle_counts.get(label, 0) + 1

    last_type = logs[0].workout_type if logs else None
    return FitnessStatsRead(
        workouts_this_week=workouts_this_week,
        total_workouts=len(logs),
        current_streak_days=streak,
        last_workout_type=last_type,
        muscle_counts=muscle_counts,
    )


def _estimate_targets(profile: MemberBodyProfile | None) -> tuple[int, int]:
    if profile is None:
        return 2200, 140
    weight = float(profile.weight_kg)
    height = float(profile.height_cm)
    age = profile.age or 26
    bmr = 10 * weight + 6.25 * height - 5 * age
    tdee = bmr * (1.35 if profile.workout_days_per_week <= 3 else 1.52)

    if profile.fitness_goal == FitnessGoal.FAT_LOSS:
        calories = max(1450, int(round(tdee - 450)))
        protein = int(round(weight * 2.0))
    elif profile.fitness_goal == FitnessGoal.MUSCLE_GAIN:
        calories = int(round(tdee + 320))
        protein = int(round(weight * 2.1))
    elif profile.fitness_goal == FitnessGoal.STRENGTH:
        calories = int(round(tdee + 220))
        protein = int(round(weight * 2.0))
    else:
        calories = int(round(tdee))
        protein = int(round(weight * 1.7))

    return calories, max(80, protein)


def _build_split_catalog(
    goal: FitnessGoal,
    level: ExperienceLevel,
) -> list[WorkoutSplitRecommendation]:
    rep_scheme = (
        "3x10-12"
        if level == ExperienceLevel.BEGINNER
        else "4x8-10"
        if level == ExperienceLevel.INTERMEDIATE
        else "4x6-8 + top set"
    )
    if goal == FitnessGoal.STRENGTH:
        rep_scheme = "5x5" if level != ExperienceLevel.BEGINNER else "3x6-8"

    chest_push = WorkoutSplitRecommendation(
        title="Chest, Shoulders & Triceps (Push)",
        workout_type="Chest Day",
        muscle_groups="Chest, Front Delts, Triceps",
        exercises_summary=(
            f"Barbell Bench Press {rep_scheme}, Incline Dumbbell Press {rep_scheme}, "
            "Overhead Shoulder Press 3x10, Cable Fly 3x12, Rope Tricep Pushdown 3x12"
        ),
        duration_minutes=50,
        estimated_calories=340,
        rationale="Builds pressing strength and balanced upper-body hypertrophy.",
    )
    leg_day = WorkoutSplitRecommendation(
        title="Lower Body Power (Leg Day)",
        workout_type="Leg Day",
        muscle_groups="Quads, Hamstrings, Glutes, Calves",
        exercises_summary=(
            f"Back Squat or Goblet Squat {rep_scheme}, Romanian Deadlift {rep_scheme}, "
            "Walking Lunges 3x12/leg, Seated Leg Curl 3x12, Standing Calf Raises 4x15"
        ),
        duration_minutes=55,
        estimated_calories=420,
        rationale="High metabolic demand driving lower-body strength and calorie expenditure.",
    )
    back_pull = WorkoutSplitRecommendation(
        title="Back & Biceps (Pull)",
        workout_type="Back + Biceps",
        muscle_groups="Lats, Upper Back, Rear Delts, Biceps",
        exercises_summary=(
            f"Lat Pulldown or Pull-Ups {rep_scheme}, Seated Cable Row {rep_scheme}, "
            "Face Pulls 3x15, Dumbbell Hammer Curls 3x12, EZ-Bar Curls 3x10"
        ),
        duration_minutes=50,
        estimated_calories=330,
        rationale="Strengthens posture, pulling mechanics, and arm thickness.",
    )
    leg_arms = WorkoutSplitRecommendation(
        title="Leg + Arms Hybrid",
        workout_type="Leg + Arms",
        muscle_groups="Quads, Hamstrings, Biceps, Triceps",
        exercises_summary=(
            f"Leg Press {rep_scheme}, Hamstring Curl 3x12, Dumbbell Bicep Curl 3x12, "
            "Overhead Tricep Extension 3x12, Planks 3x45s"
        ),
        duration_minutes=50,
        estimated_calories=380,
        rationale="Pairs lower-body stimulus with focused arm volume for time-efficient splits.",
    )
    cardio_core = WorkoutSplitRecommendation(
        title="Metabolic Cardio & Core Conditioning",
        workout_type="Cardio",
        muscle_groups="Cardiovascular, Core, Full Body",
        exercises_summary=(
            "20 min Zone-2 Incline Treadmill Walk or Cycling, 5x 1-min Row/Bike Sprints, "
            "Hanging Knee Raises 3x12, Russian Twists 3x20, Dead Bugs 3x12"
        ),
        duration_minutes=40,
        estimated_calories=410,
        rationale="Boosts VO2 capacity, recovery, and fat oxidation without heavy joint fatigue.",
    )

    if goal == FitnessGoal.FAT_LOSS:
        return [cardio_core, leg_day, chest_push, back_pull]
    if goal == FitnessGoal.ENDURANCE:
        return [cardio_core, leg_arms, back_pull, chest_push]
    return [chest_push, leg_day, back_pull, leg_arms, cardio_core]


def _pick_balanced_today(
    catalog: list[WorkoutSplitRecommendation],
    recent_logs: list[WorkoutLog],
) -> WorkoutSplitRecommendation:
    if not recent_logs:
        return catalog[0]
    last_type = recent_logs[0].workout_type.lower()
    for item in catalog:
        item_type = item.workout_type.lower()
        if item_type == last_type:
            continue
        if "leg" in last_type and "leg" in item_type:
            continue
        if "chest" in last_type and "chest" in item_type:
            continue
        return item
    return catalog[1] if len(catalog) > 1 else catalog[0]


def _try_gemini_enhancement(
    profile: MemberBodyProfile | None,
    recent_logs: list[WorkoutLog],
    fallback: FitnessRecommendationResponse,
) -> FitnessRecommendationResponse | None:
    if not settings.GEMINI_API_KEY:
        return None
    prompt_context = {
        "bmi": str(profile.bmi) if profile else "unknown",
        "bmi_category": profile.bmi_category if profile else "unknown",
        "weight_kg": str(profile.weight_kg) if profile else "unknown",
        "height_cm": str(profile.height_cm) if profile else "unknown",
        "age": profile.age if profile else None,
        "goal": profile.fitness_goal.value if profile else "general_fitness",
        "level": profile.experience_level.value if profile else "beginner",
        "days_per_week": profile.workout_days_per_week if profile else 4,
        "injuries": profile.injuries_or_notes if profile else None,
        "recent_workouts": [
            {"date": w.workout_date.isoformat(), "type": w.workout_type}
            for w in recent_logs[:5]
        ],
    }
    instruction = (
        "Return ONLY valid JSON with key 'summary' "
        "(2 concise tailored sentences of exercise/nutrition coaching) "
        f"for this gym member profile: {json.dumps(prompt_context)}"
    )
    try:
        resp = httpx.post(
            "https://generativelanguage.googleapis.com/v1beta/models/"
            "gemini-2.5-flash:generateContent",
            headers={"x-goog-api-key": settings.GEMINI_API_KEY},
            json={"contents": [{"parts": [{"text": instruction}]}]},
            timeout=6.0,
        )
        resp.raise_for_status()
        data = resp.json()
        raw_text = data["candidates"][0]["content"]["parts"][0]["text"].strip()
        cleaned = raw_text.strip("`").replace("json\n", "", 1).strip()
        parsed = json.loads(cleaned)
        if isinstance(parsed.get("summary"), str) and parsed["summary"].strip():
            fallback.summary = parsed["summary"].strip()
            fallback.generated_by = "gemini-2.5-flash"
            return fallback
    except Exception:
        return None
    return None


def build_exercise_recommendations(
    profile: MemberBodyProfile | None,
    recent_logs: list[WorkoutLog],
) -> FitnessRecommendationResponse:
    goal = profile.fitness_goal if profile else FitnessGoal.GENERAL_FITNESS
    level = profile.experience_level if profile else ExperienceLevel.BEGINNER
    calories, protein = _estimate_targets(profile)
    catalog = _build_split_catalog(goal, level)
    todays_focus = _pick_balanced_today(catalog, recent_logs)

    bmi_text = (
        f"BMI {profile.bmi} ({profile.bmi_category})"
        if profile
        else "your body metrics (add height & weight for BMI precision)"
    )
    goal_label = goal.value.replace("_", " ").title()
    last_note = (
        f" Since your latest session was {recent_logs[0].workout_type}, "
        f"today shifts focus to {todays_focus.title} for optimal muscle recovery."
        if recent_logs
        else ""
    )
    injury_note = (
        f" Note taken on limits: '{profile.injuries_or_notes}' "
        "— keep form controlled and avoid pain."
        if profile and profile.injuries_or_notes
        else ""
    )

    summary = (
        f"Based on {bmi_text} and your {goal_label} goal ({level.value}), "
        f"target ~{calories} kcal/day with ~{protein}g protein.{last_note}{injury_note}"
    )

    result = FitnessRecommendationResponse(
        generated_by="GymGrid AI Coach",
        summary=summary,
        bmi=profile.bmi if profile else None,
        bmi_category=profile.bmi_category if profile else None,
        daily_calorie_target=calories,
        protein_target_g=protein,
        todays_focus=todays_focus,
        weekly_plan=catalog,
    )
    gemini_enhanced = _try_gemini_enhancement(profile, recent_logs, result)
    return gemini_enhanced or result
