from django.utils import timezone
from rest_framework import serializers

from apps.habits.models import Habit, SupplementPlan
from apps.nutrition.models import MealPlan
from apps.training.models import Program

from .models import ClientPackage


class ClientPackageSerializer(serializers.ModelSerializer):
    status = serializers.SerializerMethodField()
    days_left = serializers.SerializerMethodField()
    week = serializers.SerializerMethodField()
    can_schedule = serializers.SerializerMethodField()
    assigned_by_name = serializers.SerializerMethodField()
    plans = serializers.SerializerMethodField()
    pending = serializers.SerializerMethodField()

    class Meta:
        model = ClientPackage
        fields = ["id", "name", "weeks", "week", "price", "service_type", "start_date", "end_date", "status",
                  "days_left", "can_schedule", "amount_paid", "paid_on", "notify", "note", "assigned_by_name",
                  "ended_reason", "changes", "pending", "program", "meal_plan", "supplement_plan", "habit_ids", "plans",
                  "created_at"]

    def get_status(self, o):
        return o.status()

    def get_days_left(self, o):
        return max(0, o.days_left())

    def get_week(self, o):
        """Week N of the package today (null before it starts)."""
        today = timezone.localdate()
        if o.start_date > today:
            return None
        return min(o.weeks, (min(today, o.end_date) - o.start_date).days // 7 + 1)

    def get_can_schedule(self, o):
        from .services import _can_schedule

        return o.state == ClientPackage.State.DRAFT and _can_schedule(o.client, timezone.localdate())

    def get_assigned_by_name(self, o):
        return o.assigned_by.full_name if o.assigned_by_id and o.assigned_by else ""

    def get_pending(self, o):
        from .services import pending_view

        return pending_view(o)

    def get_plans(self, o):
        """What it gives: the plans the client follows (their own copy's name once started), else the picked ones."""
        pa, ma, sa = o.program_assignment, o.meal_assignment, o.supplement_assignment
        habits = list(Habit.all_objects.filter(id__in=o.habit_ids or []).values_list("name", flat=True))
        prog = pa.effective_program if pa else o.program
        return {
            "workout": {"name": prog.name, "weeks": prog.weeks} if prog else None,
            "meal": {"name": (ma.followed if ma else o.meal_plan).name} if (ma or o.meal_plan) else None,
            "supplements": {"name": (sa.followed if sa else o.supplement_plan).name} if (sa or o.supplement_plan)
            else None,
            "habits": habits,
        }


def _check_paid_on(v):
    if v and v > timezone.localdate():
        raise serializers.ValidationError("Payment date can't be in the future.")
    return v


class PackageWriteSerializer(serializers.Serializer):
    """The package builder (client profile → Package → New package / Edit draft)."""

    name = serializers.CharField(max_length=80)
    weeks = serializers.IntegerField(min_value=1, max_value=52)
    price = serializers.DecimalField(max_digits=10, decimal_places=2, required=False, allow_null=True, min_value=0)
    service_type = serializers.CharField(max_length=40, required=False, allow_blank=True, default="")
    program = serializers.PrimaryKeyRelatedField(queryset=Program.objects.filter(is_master=True), required=False,
                                                 allow_null=True)
    meal_plan = serializers.PrimaryKeyRelatedField(queryset=MealPlan.objects.filter(is_master=True), required=False,
                                                   allow_null=True)
    supplement_plan = serializers.PrimaryKeyRelatedField(queryset=SupplementPlan.objects.filter(is_master=True),
                                                         required=False, allow_null=True)
    habits = serializers.PrimaryKeyRelatedField(queryset=Habit.objects.all(), many=True, required=False)
    start_date = serializers.DateField(required=False, allow_null=True)
    draft = serializers.BooleanField(default=False)
    notify = serializers.BooleanField(default=True)
    amount_paid = serializers.DecimalField(max_digits=10, decimal_places=2, required=False, allow_null=True,
                                           min_value=0)
    paid_on = serializers.DateField(required=False, allow_null=True)
    note = serializers.CharField(max_length=200, required=False, allow_blank=True, default="")

    def validate_name(self, v):
        v = v.strip()
        if len(v) < 2:
            raise serializers.ValidationError("Give the package a name.")
        return v

    def validate_paid_on(self, v):
        return _check_paid_on(v)

    def validate_program(self, v):
        if v is not None and v.archived_at:
            raise serializers.ValidationError("This workout plan is archived. Pick another one.")
        return v

    def validate(self, attrs):
        if not self.partial and not any(attrs.get(k) for k in ("program", "meal_plan", "supplement_plan", "habits")):
            raise serializers.ValidationError(["Add at least one plan: workout, meal plan, supplements or habits."])
        if "habits" in attrs:
            attrs["habit_ids"] = [str(h.id) for h in attrs.pop("habits")]
        return attrs
