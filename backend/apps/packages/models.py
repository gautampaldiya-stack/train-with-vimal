"""Packages (tracker N, D-97): what a client buys. A package bundles a workout plan, a meal plan, a supplement plan
and habits for a number of weeks at a price. It is built for one client in the client profile (Probid 1 Dec: no
library page); it starts all of them on its start date and ends them on its end date."""
import uuid
from datetime import timedelta

from django.conf import settings
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.utils import timezone

from apps.common.models import TimeStampedModel

ENDING_SOON_DAYS = 15  # "Ending soon" from 15 days before the end; the next package can be scheduled from then
AT_RISK_DAYS = 10  # "At risk / Action required" from 10 days before the end (no next package yet)
ALERT_DAYS = (15, 10, 5)  # Vimal and the coach hear about it on these days

SERVICE_TYPES = ["Weight loss", "Weight gain", "Muscle gain", "Body recomposition", "General fitness",
                 "Strength", "Sports performance", "Rehab / mobility"]


class ClientPackage(TimeStampedModel):
    """One package for one client. `state` is what was decided (draft / on = scheduled-or-running / ended);
    `status` adds the dates: Scheduled before the start, Active, Ending soon in the last 15 days, Completed."""

    class State(models.TextChoices):
        DRAFT = "draft", "Draft"
        ON = "on", "On"
        ENDED = "ended", "Ended"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    client = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="packages")
    name = models.CharField(max_length=80)
    weeks = models.PositiveSmallIntegerField(validators=[MinValueValidator(1), MaxValueValidator(52)])
    price = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    service_type = models.CharField(max_length=40, blank=True, default="")
    start_date = models.DateField()
    end_date = models.DateField()
    state = models.CharField(max_length=6, choices=State.choices, default=State.ON, db_index=True)
    ended_reason = models.CharField(max_length=12, blank=True, default="")  # completed / ended / replaced
    amount_paid = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)  # a record only
    paid_on = models.DateField(null=True, blank=True)
    notify = models.BooleanField(default=True)
    note = models.CharField(max_length=200, blank=True, default="")
    # What it bundles (master plans picked in the builder); a draft keeps only these
    program = models.ForeignKey("training.Program", null=True, blank=True, on_delete=models.SET_NULL, related_name="+")
    meal_plan = models.ForeignKey("nutrition.MealPlan", null=True, blank=True, on_delete=models.SET_NULL,
                                  related_name="+")
    supplement_plan = models.ForeignKey("habits.SupplementPlan", null=True, blank=True, on_delete=models.SET_NULL,
                                        related_name="+")
    assigned_by = models.ForeignKey(settings.AUTH_USER_MODEL, null=True, on_delete=models.SET_NULL, related_name="+")
    # What the package started for this client (so ending or removing it ends exactly those)
    program_assignment = models.ForeignKey("training.ProgramAssignment", null=True, blank=True,
                                           on_delete=models.SET_NULL, related_name="+")
    meal_assignment = models.ForeignKey("nutrition.MealPlanAssignment", null=True, blank=True,
                                        on_delete=models.SET_NULL, related_name="+")
    supplement_assignment = models.ForeignKey("habits.SupplementAssignment", null=True, blank=True,
                                              on_delete=models.SET_NULL, related_name="+")
    habit_ids = models.JSONField(default=list, blank=True)  # library habits it bundles (picked in the builder)
    started = models.BooleanField(default=False)  # the start-day work ran (habits swapped, "starts today" sent)
    alerts_sent = models.JSONField(default=list, blank=True)  # 15 / 10 / 5 already told
    converted = models.BooleanField(default=False)  # made from the plans the client already had (migration)
    # Plans changed while it ran (Edit package, Probid 2 Dec): [{slot, label, from, to, on, by}]
    changes = models.JSONField(default=list, blank=True)
    pending = models.JSONField(default=dict, blank=True)  # plan change waiting for next Monday (D-101)

    class Meta:
        ordering = ["-start_date", "-created_at"]
        indexes = [models.Index(fields=["client", "state"]), models.Index(fields=["state", "end_date"])]

    def __str__(self):
        return f"{self.name} · {self.client_id}"

    @staticmethod
    def end_for(start, weeks):
        return start + timedelta(weeks=weeks) - timedelta(days=1)

    def days_left(self, today=None):
        today = today or timezone.localdate()
        return (self.end_date - today).days + 1

    def status(self, today=None):
        today = today or timezone.localdate()
        if self.state == self.State.DRAFT:
            return "draft"
        if self.state == self.State.ENDED or self.end_date < today:
            return "completed"
        if self.start_date > today:
            return "scheduled"
        if self.days_left(today) <= ENDING_SOON_DAYS:
            return "ending_soon"
        return "active"
