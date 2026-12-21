from django.urls import path
from rest_framework.routers import DefaultRouter

from . import dashboard, widget
from .views import ActivityViewSet

router = DefaultRouter()
router.register("activity", ActivityViewSet, basename="activity")

urlpatterns = [
    path("dashboard/admin/", dashboard.AdminDashboardView.as_view(), name="dashboard-admin"),
    path("dashboard/trainer/", dashboard.TrainerDashboardView.as_view(), name="dashboard-trainer"),
    path("dashboard/trainer/activity/", dashboard.TrainerActivityView.as_view(), name="dashboard-trainer-activity"),
    path("dashboard/dismiss/", dashboard.DismissView.as_view(), name="dashboard-dismiss"),
    path("me/home/", dashboard.ClientHomeView.as_view(), name="my-home"),
    path("me/home/layout/", dashboard.HomeLayoutView.as_view(), name="my-home-layout"),
    path("me/widget/", widget.ClientWidgetView.as_view(), name="my-widget"),
    path("me/widget/token/", widget.WidgetTokenView.as_view(), name="my-widget-token"),
    path("me/widget/water/", widget.WidgetWaterView.as_view(), name="my-widget-water"),
    *router.urls,
]
