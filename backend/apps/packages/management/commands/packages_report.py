"""Packages made from the plans clients already had (tracker N9): makes any still missing and lists the clients
who could not get one (no workout or meal plan running)."""
from django.core.management.base import BaseCommand

from apps.packages.services import convert_existing


class Command(BaseCommand):
    help = "Make packages from running plans (best effort) and report the clients left without one."

    def handle(self, *args, **opts):
        made, skipped = convert_existing(stdout=self.stdout)
        self.stdout.write(self.style.SUCCESS(f"{made} packages made, {len(skipped)} clients without one."))
